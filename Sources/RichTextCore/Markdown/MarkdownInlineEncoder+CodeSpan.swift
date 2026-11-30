// MarkdownInlineEncoder+CodeSpan.swift
// SwiftRichText
//
// This source code is licensed under the MIT License (MIT) found in the
// LICENSE file in the root directory of this source tree.

import Foundation

extension MarkdownInlineEncoder {
    /// A code span: a backtick fence one longer than the longest backtick run
    /// inside, padded with a space where CommonMark would otherwise strip or
    /// misread the content's edges. Nothing inside is escaped.
    ///
    /// No line-start escaping is needed: a fence of three or more backticks
    /// at the start of a line can't open a fenced code block, since the rest
    /// of the line (its info string) holds the closing fence, and a backtick
    /// fence's info string can't contain backticks.
    static func codeSpan(_ characters: [Character]) -> String {
        let content = String(characters)
        var longest = 0
        var current = 0
        for character in content {
            current = character == "`" ? current + 1 : 0
            longest = max(longest, current)
        }
        let fence = String(repeating: "`", count: longest + 1)
        let allSpaces = content.allSatisfy { $0 == " " }
        let pad = content.first == "`" || content.last == "`"
            || (!allSpaces && content.first == " " && content.last == " ")
        return pad ? fence + " " + content + " " + fence : fence + content + fence
    }
}
