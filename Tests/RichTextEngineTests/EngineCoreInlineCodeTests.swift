// EngineCoreInlineCodeTests.swift
// SwiftRichText
//
// This source code is licensed under the MIT License (MIT) found in the
// LICENSE file in the root directory of this source tree.

import Foundation
import RichTextCore
@testable import RichTextEngine
import Testing

/// Inline code is exclusive: a code run never carries bold, italic,
/// underline, strikethrough or a text color.
struct EngineCoreInlineCodeTests {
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

    private func code(_ text: String) -> AttributedString {
        var a = Sem.block(text)
        a.inlineCode = true
        return a
    }

    /// "a" + code "b" + "c" in one paragraph.
    private var plainCodePlain: AttributedString {
        Sem.block("a") + code("b") + Sem.block("c")
    }

    @Test func codeClearsOtherMarks() {
        let doc = Sem.with(Sem.block("ab"), bold: true, italic: true, underline: true, strikethrough: true, color: red)
        let result = apply(.toggleInlineCode, doc, TextSelection(location: 0, length: 2))
        #expect(result.text == code("ab"))
        #expect(result.typingAttributes.inlineCode)
        #expect(!result.typingAttributes.bold)
        #expect(result.typingAttributes.textColor == nil)
    }

    /// Markdown ends a code span at a soft line break, so the break itself
    /// never carries code; code on it couldn't survive a round trip.
    @Test func codeSkipsSoftLineBreaks() {
        let result = apply(.toggleInlineCode, Sem.block("a\u{2028}b"), TextSelection(location: 0, length: 3))
        #expect(result.text == code("a") + Sem.block("\u{2028}") + code("b"))
    }

    @Test func ingestTakesCodeOffSoftLineBreaks() {
        let normalized = EngineCore.normalizedIngest(
            code("a\u{2028}b"),
            selection: TextSelection(location: 0, length: 0)
        )
        #expect(normalized?.text == code("a") + Sem.block("\u{2028}") + code("b"))
    }

    @Test func togglingCodeOffRemovesOnlyCode() {
        let all = TextSelection(location: 0, length: 2)
        let result = apply(.toggleInlineCode, code("ab"), all)
        #expect(result.text == Sem.block("ab"))
        #expect(!result.typingAttributes.inlineCode)
    }

    @Test func togglingCodeOnAMixedSelectionTurnsItAllOn() {
        let result = apply(.toggleInlineCode, plainCodePlain, TextSelection(location: 0, length: 3))
        #expect(result.text == code("abc"))
    }

    @Test func boldSkipsCode() {
        let result = apply(.toggleBold, plainCodePlain, TextSelection(location: 0, length: 3))
        let expected = Sem.with(Sem.block("a"), bold: true) + code("b") + Sem.with(Sem.block("c"), bold: true)
        #expect(result.text == expected)
    }

    @Test func colorSkipsCode() {
        let result = apply(.setTextColor(red), plainCodePlain, TextSelection(location: 0, length: 3))
        let expected = Sem.with(Sem.block("a"), color: red) + code("b") + Sem.with(Sem.block("c"), color: red)
        #expect(result.text == expected)
        #expect(state(result.text, result.selection).textColor == red)
        #expect(!state(result.text, result.selection).isTextColorMixed)
    }

    @Test func boldOnAllCodeDoesNothing() {
        let doc = code("ab")
        let selection = TextSelection(location: 0, length: 2)
        let result = apply(.toggleBold, doc, selection)
        #expect(result.text == doc)
        #expect(state(result.text, selection).bold == .off)
        #expect(state(result.text, selection).inlineCode == .on)
    }

    @Test func colorOnAllCodeDoesNothing() {
        let doc = code("ab")
        let result = apply(.setTextColor(red), doc, TextSelection(location: 0, length: 2))
        #expect(result.text == doc)
    }

    @Test func caretInCodeIgnoresBold() {
        let typing = TypingAttributes(inlineCode: true)
        let result = apply(.toggleBold, Sem.block("ab"), TextSelection(location: 1, length: 0), typing: typing)
        #expect(result.typingAttributes == typing)
    }

    @Test func caretInCodeIgnoresColor() {
        let typing = TypingAttributes(inlineCode: true)
        let result = apply(.setTextColor(red), Sem.block("ab"), TextSelection(location: 1, length: 0), typing: typing)
        #expect(result.typingAttributes == typing)
    }

    @Test func codeAtCaretClearsTypingMarks() {
        let typing = TypingAttributes(bold: true, underline: true, textColor: red)
        let result = apply(.toggleInlineCode, Sem.block("ab"), TextSelection(location: 1, length: 0), typing: typing)
        #expect(result.typingAttributes == TypingAttributes(inlineCode: true))
    }

    @Test func codeOffAtCaretClearsOnlyCode() {
        let typing = TypingAttributes(inlineCode: true)
        let result = apply(.toggleInlineCode, Sem.block("ab"), TextSelection(location: 1, length: 0), typing: typing)
        #expect(result.typingAttributes == TypingAttributes())
    }

    @Test func formatStateIgnoresCodeForMarks() {
        let doc = Sem.with(Sem.block("a"), bold: true, color: red) + code("b")
        let s = state(doc, TextSelection(location: 0, length: 2))
        #expect(s.bold == .on)
        #expect(s.inlineCode == .mixed)
        #expect(s.textColor == red)
        #expect(!s.isTextColorMixed)
    }

    @Test func formatStateAtCaretReadsTypingCode() {
        let s = EngineCore.formatState(
            of: Sem.block("ab"),
            selection: TextSelection(location: 1, length: 0),
            typingAttributes: TypingAttributes(inlineCode: true)
        )
        #expect(s.inlineCode == .on)
    }

    @Test func typingAttributesAtCaretPickUpCode() {
        let typing = EngineCore.typingAttributes(at: TextSelection(location: 2, length: 0), in: plainCodePlain)
        #expect(typing.inlineCode)
    }

    @Test func ingestMakesCodeExclusive() {
        var doc = code("ab")
        doc.bold = true
        doc.textColor = red
        let normalized = EngineCore.normalizedIngest(doc, selection: TextSelection(location: 0, length: 0))
        #expect(normalized?.text == code("ab"))
    }

    @Test func exclusiveCodeLeavesCompliantTextAlone() {
        let doc = Sem.with(Sem.block("a"), bold: true) + code("b")
        #expect(EngineCore.exclusiveCode(doc) == doc)
        #expect(EngineCore.normalizedIngest(doc, selection: TextSelection(location: 0, length: 0)) == nil)
    }

    @Test func ingestKeepsMarksWhenCodeIsDisallowed() {
        var doc = code("ab")
        doc.bold = true
        let normalized = EngineCore.normalizedIngest(
            doc,
            selection: TextSelection(location: 0, length: 0),
            allowing: .html
        )
        #expect(normalized?.text == Sem.with(Sem.block("ab"), bold: true))
    }

    @Test func profileStripsCode() {
        #expect(EngineCore.strippingDisallowed(code("ab"), allowing: .html) == Sem.block("ab"))
        #expect(EngineCore.strippingDisallowed(code("ab"), allowing: .markdown) == code("ab"))
        let typing = EngineCore.strippingDisallowed(TypingAttributes(inlineCode: true), allowing: .html)
        #expect(!typing.inlineCode)
    }

    @Test func toggleInlineCodeIsAllowedOnlyWithInlineCode() {
        #expect(FormatCommand.toggleInlineCode.isAllowed(by: .markdown))
        #expect(FormatCommand.toggleInlineCode.isAllowed(by: .all))
        #expect(!FormatCommand.toggleInlineCode.isAllowed(by: .html))
        #expect(!FormatCommand.toggleInlineCode.isAllowed(by: [.bold]))
    }
}
