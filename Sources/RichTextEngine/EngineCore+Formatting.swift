// EngineCore+Formatting.swift
// SwiftRichText
//
// This source code is licensed under the MIT License (MIT) found in the
// LICENSE file in the root directory of this source tree.

import Foundation
import RichTextCore

extension EngineCore {
    /// `text` with everything `allowed` excludes removed: disallowed inline
    /// marks and color are cleared, and a block with a disallowed role becomes
    /// a paragraph. The characters never change.
    static func strippingDisallowed(
        _ text: AttributedString,
        allowing allowed: RichTextFormatting
    ) -> AttributedString {
        guard !allowed.isSuperset(of: .all) else {
            return text
        }
        var result = text
        for run in text.runs {
            let range = run.range
            if run.bold != nil, !allowed.contains(.bold) {
                result[range].bold = nil
            }
            if run.italic != nil, !allowed.contains(.italic) {
                result[range].italic = nil
            }
            if run.underline != nil, !allowed.contains(.underline) {
                result[range].underline = nil
            }
            if run.strikethrough != nil, !allowed.contains(.strikethrough) {
                result[range].strikethrough = nil
            }
            if run.textColor != nil, !allowed.contains(.textColor) {
                result[range].textColor = nil
            }
            if run.inlineCode != nil, !allowed.contains(.inlineCode) {
                result[range].inlineCode = nil
            }
            if let style = run.blockStyle, !allowed.allows(style) {
                result[range].blockStyle = .paragraph
            }
        }
        return result
    }

    /// `typingAttributes` without anything `allowed` excludes, so text typed
    /// next can't carry it either.
    static func strippingDisallowed(
        _ typingAttributes: TypingAttributes,
        allowing allowed: RichTextFormatting
    ) -> TypingAttributes {
        var result = typingAttributes
        for (flag, option) in [
            (InlineFlag.bold, RichTextFormatting.bold), (.italic, .italic),
            (.underline, .underline), (.strikethrough, .strikethrough),
            (.inlineCode, .inlineCode),
        ] where !allowed.contains(option) {
            result[flag] = false
        }
        if !allowed.contains(.textColor) {
            result.textColor = nil
        }
        if let style = result.blockStyle, !allowed.allows(style) {
            result.blockStyle = .paragraph
        }
        return result
    }

    /// `text` with bold, italic, underline, strikethrough and text color
    /// removed from every inline code run: code is exclusive of every other
    /// inline attribute, so a code run keeps only `inlineCode` (and its block
    /// role). Soft line breaks lose code too (see `clearCodeOnSoftBreaks`).
    /// Returns `text` itself when nothing needs removing.
    static func exclusiveCode(_ text: AttributedString) -> AttributedString {
        var result = text
        for run in text.runs where run.inlineCode == true {
            if run.bold != nil || run.italic != nil || run.underline != nil
                || run.strikethrough != nil || run.textColor != nil
            {
                clearMarks(in: &result, range: run.range)
            }
            clearCodeOnSoftBreaks(in: &result, range: run.range)
        }
        return result
    }

    /// `text` with every code line made literal: inline marks, inline code
    /// and color removed, and each soft line break replaced by `\n`, which
    /// splits the line in two (a code line holds no soft break; Markdown
    /// writes each line of a fence on its own line). The swap keeps lengths
    /// equal, so offsets stay valid. Returns `text` itself when nothing needs
    /// changing.
    static func literalCodeBlocks(_ text: AttributedString) -> AttributedString {
        var result = text
        var softBreaks: [Int] = []
        for run in text.runs where run.blockStyle?.isCodeBlock == true {
            if run.bold != nil || run.italic != nil || run.underline != nil
                || run.strikethrough != nil || run.textColor != nil || run.inlineCode != nil
            {
                clearMarks(in: &result, range: run.range)
                result[run.range].inlineCode = nil
            }
            var index = run.range.lowerBound
            while index < run.range.upperBound {
                if text.characters[index] == RichTextHTML.softLineBreak {
                    softBreaks.append(TextOffsets.offset(of: index, in: text))
                }
                index = text.index(afterCharacter: index)
            }
        }
        // Back to front, so earlier offsets stay valid.
        for offset in softBreaks.reversed() {
            let range = TextOffsets.range(TextSelection(location: offset, length: 1), in: result)
            result.replaceSubrange(range, with: AttributedString("\n"))
        }
        return result
    }

    /// Removes inline code from the soft line breaks in `range`. Markdown ends
    /// a code span at a break, so code on the break itself couldn't survive a
    /// round trip; the code on either side stays.
    static func clearCodeOnSoftBreaks(in text: inout AttributedString, range: Range<AttributedString.Index>) {
        var index = range.lowerBound
        while index < range.upperBound {
            let next = text.index(afterCharacter: index)
            if text.characters[index] == RichTextHTML.softLineBreak {
                text[index ..< next].inlineCode = nil
            }
            index = next
        }
    }

    /// Removes every inline attribute that inline code excludes from `range`.
    static func clearMarks(in text: inout AttributedString, range: Range<AttributedString.Index>) {
        for flag in InlineFlag.allCases where flag != .inlineCode {
            setFlag(flag, nil, in: &text, range: range)
        }
        text[range].textColor = nil
    }
}
