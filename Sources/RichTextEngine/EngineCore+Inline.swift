// EngineCore+Inline.swift
// SwiftRichText
//
// This source code is licensed under the MIT License (MIT) found in the
// LICENSE file in the root directory of this source tree.

import Foundation
import RichTextCore

extension EngineCore {
    /// The two kinds of inline edit: toggle a boolean flag, or set a color.
    enum InlineEdit {
        case flag(InlineFlag)
        case color(RichTextColor?)
    }

    /// Applies an inline edit to the selected characters, or — for a caret —
    /// to the typing attributes, so the next typed characters pick it up.
    ///
    /// Inline code is exclusive: making text code clears its other marks and
    /// color, and every other edit skips code characters (at a caret that
    /// will type code, it does nothing). Code lines are literal: every edit
    /// skips them too, and at a caret in one it does nothing.
    static func applyInline(
        _ edit: InlineEdit,
        to text: AttributedString,
        selection: TextSelection,
        typingAttributes: TypingAttributes
    ) -> EditResult {
        if selection.isCollapsed, let caret = BlockScanner.blocks(of: text, intersecting: selection).first {
            let role = (caret.isEmpty ? typingAttributes.blockStyle : nil) ?? caret.style
            if role.isCodeBlock {
                return EditResult(text: text, selection: selection, typingAttributes: typingAttributes)
            }
        }
        guard !selection.isCollapsed else {
            let typing = applyInline(edit, toTyping: typingAttributes)
            return EditResult(text: text, selection: selection, typingAttributes: typing)
        }

        // Apply per block, clipped to the selection, so the `\n` separators are
        // left unattributed. A bold separator would round-trip differently:
        // `decode(encode(x))` re-joins blocks with a bare newline, so the model
        // would no longer equal itself after a serialization round trip.
        // (Mutation never changes lengths, so the offsets stay valid.)
        let segments = BlockScanner.blocks(of: text, intersecting: selection)
            .filter { !$0.style.isCodeBlock }
            .compactMap { block -> TextSelection? in
                let lower = max(block.location, selection.lowerBound)
                let upper = min(block.location + block.length, selection.upperBound)
                return lower < upper ? TextSelection(location: lower, length: upper - lower) : nil
            }
        guard !segments.isEmpty else {
            return EditResult(text: text, selection: selection, typingAttributes: typingAttributes)
        }
        let current = formatState(of: text, selection: selection, typingAttributes: typingAttributes)
        var result = text
        var typing = typingAttributes

        if case .flag(.inlineCode) = edit {
            let turnOn = current.inlineCode != .on
            for segment in segments {
                let range = TextOffsets.range(segment, in: result)
                setFlag(.inlineCode, turnOn ? true : nil, in: &result, range: range)
                if turnOn {
                    clearMarks(in: &result, range: range)
                    clearCodeOnSoftBreaks(in: &result, range: range)
                }
            }
            typing = turnOn ? clearingMarks(typing) : typing
            typing.inlineCode = turnOn
        } else {
            // Every other edit applies only to the characters that aren't
            // code; if there are none, nothing changes.
            let pieces = segments.flatMap { nonCodePieces(of: $0, in: text) }
            guard !pieces.isEmpty else {
                return EditResult(text: text, selection: selection, typingAttributes: typingAttributes)
            }
            for piece in pieces {
                applyMark(edit, current: current, in: &result, range: TextOffsets.range(piece, in: result))
            }
            typing = applyInline(edit, toTyping: typing, current: current)
        }
        // A pending block style only applies to an empty block; formatting real
        // characters means it is stale.
        typing.blockStyle = nil
        return EditResult(text: result, selection: selection, typingAttributes: typing)
    }

    /// `typing` after `edit`. With `current` (the selection's state), a flag
    /// is set to match what the selection now has; without it (a caret), it
    /// toggles. Typing code ignores every edit but the code toggle.
    private static func applyInline(
        _ edit: InlineEdit,
        toTyping typingAttributes: TypingAttributes,
        current: FormatState? = nil
    ) -> TypingAttributes {
        var typing = typingAttributes
        switch edit {
        case .flag(.inlineCode):
            typing.inlineCode.toggle()
            if typing.inlineCode {
                typing = clearingMarks(typing)
            }
        case _ where typing.inlineCode:
            break
        case let .flag(flag):
            typing[flag] = if let current {
                current[flag] != .on
            } else {
                !typing[flag]
            }
        case let .color(color):
            // Black is the absence of a text color everywhere in the
            // system (see `RichTextColor.black`); normalize here so the
            // model never stores an explicit black run in the first
            // place. Picking black in the `ColorPicker` — which cannot
            // express "no color" directly — is how the user removes one.
            typing.textColor = color == .black ? nil : color
        }
        return typing
    }

    /// Applies a non-code `edit` to `range` of `text`. Off and mixed both turn
    /// a flag on; only a fully-on selection (`current`, which counts only
    /// non-code characters) turns it off. Off is written as *removal* so the
    /// model stays equal to a freshly decoded one, and black clears the color
    /// rather than being stored.
    private static func applyMark(
        _ edit: InlineEdit,
        current: FormatState,
        in text: inout AttributedString,
        range: Range<AttributedString.Index>
    ) {
        switch edit {
        case let .flag(flag):
            setFlag(flag, current[flag] == .on ? nil : true, in: &text, range: range)
        case let .color(color):
            text[range].textColor = color == .black ? nil : color
        }
    }

    /// The parts of `segment` that aren't inline code, as UTF-16 selections
    /// (valid in any copy of `text` whose characters haven't changed).
    private static func nonCodePieces(of segment: TextSelection, in text: AttributedString) -> [TextSelection] {
        text[TextOffsets.range(segment, in: text)].runs.filter { $0.inlineCode != true }.map { run in
            let lower = TextOffsets.offset(of: run.range.lowerBound, in: text)
            let upper = TextOffsets.offset(of: run.range.upperBound, in: text)
            return TextSelection(location: lower, length: upper - lower)
        }
    }

    /// `typing` with every inline flag but `inlineCode`, and the color, cleared.
    private static func clearingMarks(_ typing: TypingAttributes) -> TypingAttributes {
        TypingAttributes(blockStyle: typing.blockStyle, inlineCode: typing.inlineCode)
    }
}
