// EngineCoreCodeBlockTests.swift
// SwiftRichText
//
// This source code is licensed under the MIT License (MIT) found in the
// LICENSE file in the root directory of this source tree.

import Foundation
import RichTextCore
@testable import RichTextEngine
import Testing

/// Code lines are literal: no inline marks, inline code, color or soft
/// break. Making lines code clears them; other edits skip code lines.
struct EngineCoreCodeBlockTests {
    private let swift = BlockStyle.codeBlock(language: "swift")
    private let none = BlockStyle.codeBlock(language: nil)
    private let red = RichTextColor(red: 255, green: 0, blue: 0)

    private func apply(
        _ command: FormatCommand,
        _ text: AttributedString,
        _ selection: TextSelection,
        typing: TypingAttributes = TypingAttributes()
    ) -> EditResult {
        EngineCore.apply(command, to: text, selection: selection, typingAttributes: typing)
    }

    private func state(_ text: AttributedString, _ selection: TextSelection) -> FormatState {
        EngineCore.formatState(of: text, selection: selection, typingAttributes: TypingAttributes())
    }

    @Test func toggleMakesCodeAndClearsMarks() throws {
        var line = Sem.with(Sem.block("ab"), bold: true, color: red)
        try line[#require(line.range(of: "b"))].inlineCode = true
        let doc = Sem.doc(line, Sem.block("c", .heading(1)))
        let result = apply(.toggleCodeBlock, doc, TextSelection(location: 0, length: 4))
        #expect(result.text == Sem.doc(Sem.block("ab", none), Sem.block("c", none)))
    }

    @Test func toggleOnAllCodeMakesParagraphs() {
        let doc = Sem.doc(Sem.block("a", swift), Sem.block("b", swift))
        let result = apply(.toggleCodeBlock, doc, TextSelection(location: 0, length: 3))
        #expect(result.text == Sem.doc(Sem.block("a"), Sem.block("b")))
    }

    @Test func toggleOnMixedSelectionKeepsExistingLanguage() {
        let doc = Sem.doc(Sem.block("a", swift), Sem.block("b"))
        let result = apply(.toggleCodeBlock, doc, TextSelection(location: 0, length: 3))
        #expect(result.text == Sem.doc(Sem.block("a", swift), Sem.block("b", none)))
    }

    @Test func toggleAtCaretInEmptyBlockSetsPendingStyleAndClearsTypingMarks() {
        let typing = TypingAttributes(bold: true, textColor: red)
        let result = apply(.toggleCodeBlock, AttributedString(), TextSelection(location: 0, length: 0), typing: typing)
        #expect(result.typingAttributes == TypingAttributes(blockStyle: none))
    }

    @Test func setBlockStyleCodeClearsMarks() {
        let doc = Sem.with(Sem.block("ab"), italic: true)
        let result = apply(.setBlockStyle(swift), doc, TextSelection(location: 0, length: 2))
        #expect(result.text == Sem.block("ab", swift))
    }

    @Test func boldSkipsCodeLines() {
        let doc = Sem.doc(Sem.block("a"), Sem.block("b", swift), Sem.block("c"))
        let result = apply(.toggleBold, doc, TextSelection(location: 0, length: 5))
        #expect(result.text == Sem.doc(
            Sem.with(Sem.block("a"), bold: true), Sem.block("b", swift), Sem.with(Sem.block("c"), bold: true)
        ))
    }

    @Test func inlineCodeSkipsCodeLines() {
        let doc = Sem.doc(Sem.block("a"), Sem.block("b", swift))
        let result = apply(.toggleInlineCode, doc, TextSelection(location: 0, length: 3))
        var a = Sem.block("a")
        a.inlineCode = true
        #expect(result.text == Sem.doc(a, Sem.block("b", swift)))
    }

    @Test func editsOnAllCodeDoNothing() {
        let doc = Sem.doc(Sem.block("a", swift), Sem.block("b", swift))
        let all = TextSelection(location: 0, length: 3)
        for command: FormatCommand in [
            .toggleBold,
            .toggleItalic,
            .toggleUnderline,
            .toggleStrikethrough,
            .toggleInlineCode,
            .setTextColor(red),
        ] {
            #expect(apply(command, doc, all).text == doc)
        }
    }

    @Test func caretInCodeLineIgnoresMarks() {
        let doc = Sem.block("ab", swift)
        let caret = TextSelection(location: 1, length: 0)
        for command: FormatCommand in [.toggleBold, .toggleInlineCode, .setTextColor(red)] {
            #expect(apply(command, doc, caret).typingAttributes == TypingAttributes())
        }
    }

    @Test func caretInEmptyPendingCodeLineIgnoresMarks() {
        let typing = TypingAttributes(blockStyle: swift)
        let result = apply(.toggleBold, AttributedString(), TextSelection(location: 0, length: 0), typing: typing)
        #expect(result.typingAttributes == typing)
    }

    @Test func formatStateIgnoresCodeLinesForMarks() {
        let doc = Sem.doc(Sem.with(Sem.block("a"), bold: true, color: red), Sem.block("b", swift))
        let s = state(doc, TextSelection(location: 0, length: 3))
        #expect(s.bold == .on)
        #expect(s.textColor == red)
        #expect(!s.isTextColorMixed)
        #expect(s.inlineCode == .off)
    }

    @Test func ingestMakesCodeLinesLiteral() throws {
        var line = Sem.with(Sem.block("a\u{2028}b"), bold: true, color: red)
        line.blockStyle = swift
        try line[#require(line.range(of: "b"))].inlineCode = true
        let normalized = EngineCore.normalizedIngest(line, selection: TextSelection(location: 0, length: 0))
        #expect(normalized?.text == Sem.doc(Sem.block("a", swift), Sem.block("b", swift)))
    }

    @Test func literalCodeBlocksLeavesCanonicalTextAlone() {
        let doc = Sem.doc(Sem.with(Sem.block("a"), bold: true), Sem.block("b", swift))
        #expect(EngineCore.literalCodeBlocks(doc) == doc)
    }

    @Test func htmlProfileTurnsCodeIntoParagraphs() {
        #expect(EngineCore.strippingDisallowed(Sem.block("a", swift), allowing: .html) == Sem.block("a"))
        #expect(EngineCore.strippingDisallowed(Sem.block("a", swift), allowing: .markdown) == Sem.block("a", swift))
    }

    @Test func toggleCodeBlockIsAllowedOnlyWithCodeBlocks() {
        #expect(FormatCommand.toggleCodeBlock.isAllowed(by: .markdown))
        #expect(FormatCommand.toggleCodeBlock.isAllowed(by: .all))
        #expect(!FormatCommand.toggleCodeBlock.isAllowed(by: .html))
        #expect(FormatCommand.setBlockStyle(.codeBlock(language: nil)).isAllowed(by: .markdown))
        #expect(!FormatCommand.setBlockStyle(.codeBlock(language: nil)).isAllowed(by: .html))
    }

    // MARK: Paste and Return keep code literal

    private func expectCanonicalRoundTrip(_ text: AttributedString, sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(EngineCore.literalCodeBlocks(text) == text, sourceLocation: sourceLocation)
        #expect(RichTextMarkdown.decode(RichTextMarkdown.encode(text)) == text, sourceLocation: sourceLocation)
    }

    @Test func richPasteMidCodeLineIsLiteral() {
        let fragment = Sem.with(Sem.block("XY"), bold: true, color: red)
        let result = EngineCore.insert(
            fragment,
            in: Sem.block("abcd", swift),
            selection: .caret(at: 2),
            typingAttributes: TypingAttributes()
        )
        #expect(result.text == Sem.block("abXYcd", swift))
        #expect(result.selection == .caret(at: 4))
        expectCanonicalRoundTrip(result.text)
    }

    @Test func richPasteIntoEmptyInnerCodeLineIsLiteral() {
        let doc = Sem.doc(Sem.block("a", swift), Sem.block(""), Sem.block("b", swift))
        let result = EngineCore.insert(
            Sem.with(Sem.block("XY"), italic: true),
            in: doc,
            selection: .caret(at: 2),
            typingAttributes: TypingAttributes(blockStyle: swift)
        )
        #expect(result.text == Sem.doc(Sem.block("a", swift), Sem.block("XY", swift), Sem.block("b", swift)))
        expectCanonicalRoundTrip(result.text)
    }

    @Test func pasteWithSoftBreakIntoCodeSplitsTheLine() {
        let result = EngineCore.insert(
            Sem.block("X\u{2028}Y"),
            in: Sem.block("abcd", swift),
            selection: .caret(at: 2),
            typingAttributes: TypingAttributes()
        )
        #expect(result.text == Sem.doc(Sem.block("abX", swift), Sem.block("Ycd", swift)))
        #expect(result.selection == .caret(at: 5))
        expectCanonicalRoundTrip(result.text)
    }

    @Test func returnOverSelectionEndingInStyledParagraphLeavesLiteralCode() {
        let doc = Sem.doc(Sem.block("ab", swift), Sem.with(Sem.block("bold"), bold: true, color: red))
        let result = EngineCore.insertNewline(
            in: doc,
            selection: TextSelection(location: 2, length: 3),
            typingAttributes: TypingAttributes()
        )
        #expect(result.text == Sem.doc(Sem.block("ab", swift), Sem.block("ld", swift)))
        expectCanonicalRoundTrip(result.text)
    }

    // MARK: Pinning

    @Test func literalCodeBlocksSplitsOnEverySoftBreak() {
        let doc = Sem.block("a\u{2028}b\u{2028}c", swift)
        #expect(EngineCore.literalCodeBlocks(doc) == Sem.doc(
            Sem.block("a", swift),
            Sem.block("b", swift),
            Sem.block("c", swift)
        ))
    }

    @Test func literalCodeBlocksSoftBreakAtLineEdgesMakesBlankLines() {
        let doc = Sem.block("\u{2028}a\u{2028}", swift)
        let result = EngineCore.literalCodeBlocks(doc)
        #expect(String(result.characters) == "\na\n")
        #expect(result.runs.allSatisfy { $0.blockStyle == swift || String(result[$0.range].characters) == "\n" })
    }

    @Test func toggleCodeBlockAtCaretInNonEmptyLineResetsTypingAttributes() {
        let typing = TypingAttributes(bold: true, textColor: red)
        let result = apply(.toggleCodeBlock, Sem.block("ab"), .caret(at: 1), typing: typing)
        #expect(result.typingAttributes == TypingAttributes())
    }
}
