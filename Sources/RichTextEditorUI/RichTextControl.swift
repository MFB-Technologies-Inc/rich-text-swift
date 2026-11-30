// RichTextControl.swift
// SwiftRichText
//
// This source code is licensed under the MIT License (MIT) found in the
// LICENSE file in the root directory of this source tree.

import Foundation
import RichTextCore
import RichTextEngine

/// A heading level the toolbar can offer. v1 ships H1–H3.
public enum HeadingLevel: Int, Hashable, Sendable, CaseIterable {
    case h1 = 1
    case h2 = 2
    case h3 = 3
}

/// A built-in toolbar control.
///
/// The consumer picks and orders these; the package renders them:
///
/// ```swift
/// RichTextEditor(text: $doc)
///     .richTextToolbar([.bold, .italic, .textColor, .unorderedList, .heading(.h1)])
/// ```
public enum RichTextControl: Hashable, Sendable {
    case bold
    case italic
    case underline
    case strikethrough
    /// Monospaced inline code. Exclusive of the other marks and color, which
    /// the toolbar disables while the selection is code.
    case inlineCode
    case textColor
    case unorderedList
    case orderedList
    /// Code block: whole lines of literal text, as in a Markdown fence. Markdown only.
    case codeBlock
    case heading(HeadingLevel)
    /// One "Aa" button that opens a panel of paragraph styles (body text and
    /// every heading level) and text color. It takes the width of a single
    /// button where `.heading(_:)` and `.textColor` take one each.
    case paragraphStyleAndColor
}

/// The mapping below is deliberately **internal**: its signatures name
/// `FormatCommand`/`FormatState`, and exposing those publicly would open the
/// command/state seam that v1 deliberately keeps closed. Promoting
/// this to public is the additive "bring your own toolbar" work.
extension RichTextControl {
    /// The command this control sends when tapped.
    ///
    /// `nil` for the two controls that open a picker instead of acting on a
    /// tap. `.textColor`'s color comes from the system picker's own binding,
    /// which issues `.setTextColor(_:)` directly as the user picks; picking
    /// black is how the user removes the color, since the picker cannot bind
    /// an optional. `.paragraphStyleAndColor` opens a panel whose rows each
    /// send their own command.
    var command: FormatCommand? {
        switch self {
        case .bold: .toggleBold
        case .italic: .toggleItalic
        case .underline: .toggleUnderline
        case .strikethrough: .toggleStrikethrough
        case .inlineCode: .toggleInlineCode
        case .textColor: nil
        case .unorderedList: .toggleList(.unordered)
        case .orderedList: .toggleList(.ordered)
        case .codeBlock: .toggleCodeBlock
        case let .heading(level): .toggleHeading(level.rawValue)
        case .paragraphStyleAndColor: nil
        }
    }

    /// The formatting this control applies. The toolbar shows the control
    /// only when the editor's `RichTextFormatting` allows it.
    var formatting: RichTextFormatting {
        switch self {
        case .bold: .bold
        case .italic: .italic
        case .underline: .underline
        case .strikethrough: .strikethrough
        case .inlineCode: .inlineCode
        case .textColor: .textColor
        case .unorderedList: .bulletedLists
        case .orderedList: .numberedLists
        case .codeBlock: .codeBlocks
        case .heading: .headings
        // The panel holds rows of several kinds, so it is always shown; the
        // engine ignores any row's command the profile doesn't allow.
        case .paragraphStyleAndColor: []
        }
    }

    /// `controls` without those `allowed` excludes, in the order given. This
    /// is how `.richTextToolbar(.html)` on an editor allowing `.markdown`
    /// shows only Markdown's controls.
    static func visible(_ controls: [RichTextControl], allowing allowed: RichTextFormatting) -> [RichTextControl] {
        controls.filter { allowed.isSuperset(of: $0.formatting) }
    }

    /// Whether this control renders as active for the given selection.
    ///
    /// `.mixed` reads as inactive alongside `.off`: the engine
    /// turns a mixed selection fully *on* when toggled, so an inactive button
    /// correctly predicts its own tap. A `nil` `blockStyle` — a selection
    /// spanning differing block roles — is likewise inactive.
    func isActive(in state: FormatState) -> Bool {
        switch self {
        case .bold: return state.bold == .on
        case .italic: return state.italic == .on
        case .underline: return state.underline == .on
        case .strikethrough: return state.strikethrough == .on
        case .inlineCode: return state.inlineCode == .on
        case .textColor: return state.textColor != nil && !state.isTextColorMixed
        // Lit when anything the panel sets is in effect, so the user can tell
        // from the bar that the selection carries a heading or a color.
        case .paragraphStyleAndColor:
            return Self.activeHeadingLevel(in: state) != nil || Self.textColor.isActive(in: state)
        case .codeBlock: return state.blockStyle?.isCodeBlock == true
        case .unorderedList, .orderedList, .heading:
            guard let block = state.blockStyle else { return false }
            return matchesBlock(block)
        }
    }

    /// Whether the control can't be used for the given selection: code takes
    /// no other mark and no color, and a code line takes nothing inline at all,
    /// so those controls turn off inside them.
    func isDisabled(in state: FormatState) -> Bool {
        switch self {
        case .bold, .italic, .underline, .strikethrough, .textColor:
            state.inlineCode == .on || state.blockStyle?.isCodeBlock == true
        case .inlineCode:
            state.blockStyle?.isCodeBlock == true
        case .codeBlock, .unorderedList, .orderedList, .heading, .paragraphStyleAndColor:
            false
        }
    }

    private func matchesBlock(_ block: BlockStyle) -> Bool {
        switch (self, block) {
        case (.unorderedList, .listItem(.unordered, _)): true
        case (.orderedList, .listItem(.ordered, _)): true
        case let (.heading(level), .heading(blockLevel)): level.rawValue == blockLevel
        default: false
        }
    }

    /// The heading level the selection is in, or `nil` for any other block
    /// role or a selection spanning differing roles.
    static func activeHeadingLevel(in state: FormatState) -> HeadingLevel? {
        guard case let .heading(level) = state.blockStyle else {
            return nil
        }
        return HeadingLevel(rawValue: level)
    }

    /// SF Symbol name, or `nil` for a control drawn as text (or, for
    /// `.textColor`, as neither: see below).
    var systemImage: String? {
        switch self {
        case .bold: "bold"
        case .italic: "italic"
        case .underline: "underline"
        case .strikethrough: "strikethrough"
        case .inlineCode: "chevron.left.forwardslash.chevron.right"
        // `RichTextToolbar.button(for:)` branches to `TextColorControl` before
        // this property is ever consulted, so `.textColor` has no rendered
        // symbol or text — the system picker's own swatch is the control's
        // visual, not an SF Symbol standing in for it.
        case .textColor: nil
        case .unorderedList: "list.bullet"
        case .orderedList: "list.number"
        case .codeBlock: "curlybraces"
        // SF Symbols has no clean H1/H2/H3 equivalent, so headings are drawn
        // as text.
        case .heading: nil
        // Draws as "Aa", the symbol Notes and Pages use for their format panels.
        case .paragraphStyleAndColor: "textformat"
        }
    }

    /// Text to draw when there is no symbol (except `.textColor`, which has
    /// neither — see `systemImage`).
    var textLabel: String? {
        switch self {
        case let .heading(level): "H\(level.rawValue)"
        case .bold, .italic, .underline, .strikethrough, .inlineCode,
             .textColor, .unorderedList, .orderedList, .codeBlock, .paragraphStyleAndColor: nil
        }
    }

    /// VoiceOver label, and the accessibility identifier the simulator tests
    /// search the hosted hierarchy for.
    var accessibilityLabel: String {
        switch self {
        case .bold: "Bold"
        case .italic: "Italic"
        case .underline: "Underline"
        case .strikethrough: "Strikethrough"
        case .inlineCode: "Code"
        case .textColor: "Text color"
        case .unorderedList: "Bulleted list"
        case .orderedList: "Numbered list"
        case .codeBlock: "Code Block"
        case let .heading(level): "Heading \(level.rawValue)"
        case .paragraphStyleAndColor: "Format"
        }
    }
}
