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
/// HTML has no form for inline code, so losing it on save is expected: the
/// first check compares against the document without it, and the footer says
/// so. A red mark means a real codec bug.
struct HTMLTab: View {
    let document: AttributedString

    var body: some View {
        let html = RichTextHTML.encode(document)
        let decoded = RichTextHTML.decode(html)
        let hasCode = document.runs.contains { $0.inlineCode == true }
        NavigationStack {
            List {
                Section {
                    CheckRow(
                        title: "decode(encode(doc)) == doc",
                        passes: decoded == Self.htmlForm(of: document)
                    )
                    CheckRow(
                        title: "encode(decode(html)) == html",
                        passes: RichTextHTML.encode(decoded) == html
                    )
                } header: {
                    Text("Round trip")
                } footer: {
                    if hasCode {
                        Text("Inline code has no HTML form, so it is dropped on save, as expected. " +
                            "The first check leaves it out.")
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
    /// `document` as HTML can hold it: without inline code. What
    /// `decode(encode(document))` should equal.
    static func htmlForm(of document: AttributedString) -> AttributedString {
        var stripped = document
        for run in document.runs {
            stripped[run.range].inlineCode = nil
        }
        return stripped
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
