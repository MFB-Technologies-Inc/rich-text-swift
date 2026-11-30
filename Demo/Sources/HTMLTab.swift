// HTMLTab.swift
// SwiftRichText
//
// This source code is licensed under the MIT License (MIT) found in the
// LICENSE file in the root directory of this source tree.

import SwiftRichText
import SwiftUI

/// The live `RichTextHTML.encode` output of the editor's document, plus the two
/// round-trip checks worth watching while editing.
///
/// HTML has no form for inline code or code blocks, so losing them on save is
/// expected: code blocks are saved as plain paragraphs. The first check compares
/// against the document without them, and the footer says so. A red mark means
/// a real codec bug.
struct HTMLTab: View {
    let document: AttributedString

    var body: some View {
        let html = RichTextHTML.encode(document)
        let decoded = RichTextHTML.decode(html)
        let hasCodeBlock = document.runs.contains { run in
            if case .codeBlock = run.blockStyle {
                return true
            }
            return false
        }
        let hasInlineCode = document.runs.contains { $0.inlineCode == true }
        // The codec is checked on what HTML can hold, so the expected losses
        // (code, collapsed whitespace) don't show as failures.
        let htmlOfForm = RichTextHTML.encode(Self.htmlForm(of: document))
        NavigationStack {
            List {
                Section {
                    CheckRow(
                        title: "decode(encode(doc)) == doc",
                        passes: decoded == Self.htmlForm(of: document)
                    )
                    CheckRow(
                        title: "encode(decode(html)) == html",
                        passes: RichTextHTML.encode(RichTextHTML.decode(htmlOfForm)) == htmlOfForm
                    )
                } header: {
                    Text("Round trip")
                } footer: {
                    if hasCodeBlock || hasInlineCode {
                        Text(Self.lossNote(hasInlineCode: hasInlineCode, hasCodeBlock: hasCodeBlock))
                    }
                }
                Section {
                    Text(html.isEmpty ? "(empty)" : html)
                        .font(.system(.footnote, design: .monospaced))
                        .textSelection(.enabled)
                } header: {
                    Text("Encoded HTML")
                } footer: {
                    Text("\(html.utf8.count) bytes, \(document.characters.count) characters")
                }
            }
            .navigationTitle("HTML")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Copy", systemImage: "doc.on.doc") {
                        UIPasteboard.general.string = html
                    }
                }
            }
        }
    }
}

extension HTMLTab {
    /// Why the checks may differ from the document, as expected.
    static func lossNote(hasInlineCode: Bool, hasCodeBlock: Bool) -> String {
        var parts: [String] = []
        if hasInlineCode {
            parts.append("inline code is saved as plain text")
        }
        if hasCodeBlock {
            parts.append("code blocks are saved as plain paragraphs and their indentation and " +
                "repeated spaces collapse (#41)")
        }
        let sentence = parts.joined(separator: "; ")
        return sentence.prefix(1).uppercased() + sentence.dropFirst() + ", as expected. Both checks account for that."
    }

    /// `document` as HTML can hold it: without inline code, and with code
    /// lines as plain paragraphs whose whitespace is collapsed the way
    /// `RichTextHTML.decode` collapses it. What `decode(encode(document))`
    /// should equal.
    static func htmlForm(of document: AttributedString) -> AttributedString {
        var result = AttributedString()
        var start = document.startIndex
        let lines = document.characters.split(separator: "\n", omittingEmptySubsequences: false)
        for (offset, line) in lines.enumerated() {
            let end = document.index(start, offsetByCharacters: line.count)
            var piece = AttributedString(document[start ..< end])
            piece.inlineCode = nil
            if case .codeBlock = piece.runs.first?.blockStyle {
                piece = AttributedString(collapsedLikeHTML(String(line)))
                if !piece.characters.isEmpty {
                    piece.blockStyle = .paragraph
                }
            }
            if offset > 0 {
                result += AttributedString("\n")
            }
            result += piece
            start = end < document.endIndex ? document.index(afterCharacter: end) : end
        }
        return result
    }

    /// `text` as `RichTextHTML.decode` reads a paragraph: each run of space,
    /// tab, line feed, carriage return or form feed becomes one space, and
    /// the block's edges are trimmed. HTML has no way to keep indentation or
    /// repeated spaces yet (#41).
    static func collapsedLikeHTML(_ text: String) -> String {
        var collapsed = String.UnicodeScalarView()
        var afterSpace = true
        for scalar in text.unicodeScalars {
            if scalar == " " || scalar == "\t" || scalar == "\n" || scalar == "\r" || scalar == "\u{0C}" {
                if !afterSpace {
                    collapsed.append(" ")
                    afterSpace = true
                }
            } else {
                collapsed.append(scalar)
                afterSpace = false
            }
        }
        if afterSpace, !collapsed.isEmpty {
            collapsed.removeLast()
        }
        return String(collapsed)
    }
}

/// One round-trip check, shared by the HTML and Markdown tabs.
struct CheckRow: View {
    let title: String
    let passes: Bool

    var body: some View {
        LabeledContent {
            Image(systemName: passes ? "checkmark.circle.fill" : "xmark.octagon.fill")
                .foregroundStyle(passes ? .green : .red)
                .accessibilityLabel(passes ? "Passes" : "Fails")
        } label: {
            Text(title)
                .font(.system(.footnote, design: .monospaced))
        }
    }
}
