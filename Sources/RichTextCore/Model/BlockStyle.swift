// BlockStyle.swift
// SwiftRichText
//
// This source code is licensed under the MIT License (MIT) found in the
// LICENSE file in the root directory of this source tree.

import Foundation

/// The kind of list a `listItem` block belongs to.
public enum ListKind: String, Codable, Hashable, Sendable {
    case unordered
    case ordered
}

/// The semantic role of a block (a `\n`-delimited run of the flat model).
///
/// This is the invisible source-of-truth marker: it rides in
/// `AttributedString` storage as a custom attribute and drives encode/decode.
/// Role is NEVER inferred from visual values like font size.
public enum BlockStyle: Codable, Hashable, Sendable {
    case paragraph
    /// Heading level. v1 uses 1...3; the parser is responsible for clamping.
    case heading(Int)
    /// A list item, tagged with its list kind and nesting depth (0 = top level).
    case listItem(ListKind, depth: Int)
    /// A quoted block (`<blockquote>`).
    ///
    /// Deliberately **depth-less**, unlike `listItem`. The flat model has no
    /// way to express "a quote inside a quote" as anything but a role on a
    /// single block, and there is no v1 command that could create or unwind a
    /// nesting level, so a depth parameter would be a number nothing ever
    /// sets and nothing ever renders. Nested `<blockquote>` markup therefore
    /// flattens to one quoted block on import (see `HTMLDecoder`), and a
    /// list inside a quote decodes as a plain list — list membership is the
    /// more specific role and the flat model cannot hold both.
    ///
    /// v1 imports, renders and exports blockquote but offers no toolbar
    /// control for it — the v1 control set does not include one. This is
    /// import/export/render fidelity, not an authoring feature.
    case blockquote
    /// One line of a fenced code block. Adjacent lines with the same
    /// `language` form one block, the way list items form a list. A code line
    /// is literal: it carries no inline marks, inline code or soft line
    /// break. `language` is the fence's info string (`swift` in ```` ```swift ````),
    /// or `nil` for none.
    case codeBlock(language: String?)
}

extension BlockStyle {
    /// The deepest heading level the model holds. Codecs clamp to
    /// `1...maxHeadingLevel` on the way in and out.
    package static let maxHeadingLevel = 3

    /// `level` clamped to the heading levels the model holds.
    package static func clampedHeadingLevel(_ level: Int) -> Int {
        min(max(level, 1), maxHeadingLevel)
    }

    /// Whether this is a code line, of any language.
    package var isCodeBlock: Bool {
        if case .codeBlock = self {
            return true
        }
        return false
    }

    /// The role of each block in a run of `count` consecutive empty blocks
    /// lying between `previous` and `next`, the nearest non-empty blocks. An
    /// empty block has no characters to carry a role, so it takes one from
    /// its neighbours. A run between two code lines of the same language is
    /// blank code lines, however long, not paragraphs that split the block.
    /// A list is stricter: only a single empty block between two items of the
    /// same list (same kind and depth) is an empty item; a longer run is a
    /// gap in the list and has no role of its own. The encoders and
    /// `BlockScanner` all use this, so what the editor shows and what it
    /// saves agree.
    package static func roleOfEmptyBlocks(
        between previous: BlockStyle?,
        and next: BlockStyle?,
        count: Int
    ) -> BlockStyle? {
        guard let previous, previous == next else { return nil }
        switch previous {
        case .listItem: return count == 1 ? previous : nil
        case .codeBlock: return previous
        case .paragraph, .heading, .blockquote: return nil
        }
    }

    /// The role of every block, with each empty block's role resolved from
    /// its neighbours. `styles` holds one entry per block in document order,
    /// `nil` for an empty block. The result has the same count: a non-empty
    /// block keeps its own style, and an empty block gets the role
    /// `roleOfEmptyBlocks(between:and:count:)` gives its run, or `nil` when
    /// the run has none (including a run at the start or end of the
    /// document). Both `DocumentBlocks` and `BlockScanner` use this, so the
    /// run-finding lives in one place.
    package static func resolvingEmptyBlocks(_ styles: [BlockStyle?]) -> [BlockStyle?] {
        var result = styles
        var first = 0
        while first < styles.count {
            guard styles[first] == nil else {
                first += 1
                continue
            }
            var end = first
            while end < styles.count, styles[end] == nil {
                end += 1
            }
            if first > 0, end < styles.count,
               let role = roleOfEmptyBlocks(between: styles[first - 1], and: styles[end], count: end - first)
            {
                for empty in first ..< end {
                    result[empty] = role
                }
            }
            first = end
        }
        return result
    }
}
