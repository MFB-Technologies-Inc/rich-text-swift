// MarkdownEncoder+CodeBlock.swift
// SwiftRichText
//
// This source code is licensed under the MIT License (MIT) found in the
// LICENSE file in the root directory of this source tree.

import Foundation

extension MarkdownEncoder {
    /// One fenced code block from its lines, written verbatim: nothing inside
    /// a fence is escaped. The fence is backticks, one longer than the longest
    /// backtick run in the code (at least three), so no line can close it
    /// early. A language with a backtick can't follow a backtick fence, so
    /// then the fence is tildes, sized the same way against tilde runs.
    static func codeBlock(_ lines: [String], language: String?) -> String {
        let body = lines.joined(separator: "\n")
        let info = language ?? ""
        let character: Character = info.contains("`") ? "~" : "`"
        let fence = String(repeating: character, count: max(3, longestRun(of: character, in: body) + 1))
        return fence + info + "\n" + body + "\n" + fence
    }

    private static func longestRun(of character: Character, in text: String) -> Int {
        var longest = 0
        var current = 0
        for each in text {
            current = each == character ? current + 1 : 0
            longest = max(longest, current)
        }
        return longest
    }
}
