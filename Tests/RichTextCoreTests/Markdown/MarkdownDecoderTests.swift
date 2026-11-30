// MarkdownDecoderTests.swift
// SwiftRichText
//
// This source code is licensed under the MIT License (MIT) found in the
// LICENSE file in the root directory of this source tree.

import Foundation
@testable import RichTextCore
import Testing

struct MarkdownDecoderTests {
    private let ul0 = BlockStyle.listItem(.unordered, depth: 0)

    private func decode(_ markdown: String) -> AttributedString {
        RichTextMarkdown.decode(markdown)
    }

    @Test func emptyInputIsAnEmptyDocument() {
        #expect(decode("") == AttributedString())
    }

    @Test func headingsAndParagraphs() {
        #expect(decode("# H\n\npara") == Sem.doc(Sem.block("H", .heading(1)), Sem.block("para")))
    }

    @Test func deeperHeadingsClampToH3() {
        #expect(decode("#### Deep") == Sem.block("Deep", .heading(3)))
    }

    @Test func inlineMarksIncludingNonCanonicalSpellings() {
        #expect(decode("**b** *i* ~~s~~ _u_ __v__") == MD.block(
            .paragraph,
            MD.run("b", .bold), MD.run(" "), MD.run("i", .italic), MD.run(" "),
            MD.run("s", .strikethrough), MD.run(" "), MD.run("u", .italic), MD.run(" "), MD.run("v", .bold)
        ))
    }

    @Test func plusBulletsAreUnorderedItems() {
        #expect(decode("+ a\n+ b") == Sem.doc(Sem.block("a", ul0), Sem.block("b", ul0)))
    }

    @Test func nestedListsCarryDepthAndKind() {
        #expect(decode("- a\n  - b\n    - c\n- d\n\n1. x\n   - y") == Sem.doc(
            Sem.block("a", ul0),
            Sem.block("b", .listItem(.unordered, depth: 1)),
            Sem.block("c", .listItem(.unordered, depth: 2)),
            Sem.block("d", ul0),
            Sem.block("x", .listItem(.ordered, depth: 0)),
            Sem.block("y", .listItem(.unordered, depth: 1))
        ))
    }

    @Test func blockquotes() {
        #expect(decode("> a\n> b") == Sem.block("a b", .blockquote))
        #expect(decode("> > nested") == Sem.block("nested", .blockquote))
        // List membership is the more specific role; the flat model holds one.
        #expect(decode("> - x") == Sem.block("x", ul0))
    }

    @Test func hardBreaksBecomeSoftLineBreaks() {
        #expect(decode("a\\\nb") == Sem.block("a\u{2028}b"))
        #expect(decode("a  \nb") == Sem.block("a\u{2028}b"))
    }

    @Test func emptyListItemsAreDropped() {
        #expect(decode("- a\n- \n- b") == Sem.doc(Sem.block("a", ul0), Sem.block("b", ul0)))
    }

    // MARK: Code blocks

    private let swift = BlockStyle.codeBlock(language: "swift")

    @Test func fencedCodeBlockDecodesToCodeLines() {
        let markdown = "```swift\nlet a = 1\n  if x {\n\tb()\n}\n```"
        #expect(decode(markdown) == Sem.doc(
            Sem.block("let a = 1", swift),
            Sem.block("  if x {", swift),
            Sem.block("\tb()", swift),
            Sem.block("}", swift)
        ))
    }

    @Test func codeKeepsMarkdownCharactersLiterally() {
        let markdown = "```\n# not a heading\n**not bold** `x` <b>\n> no quote\n```"
        let code = BlockStyle.codeBlock(language: nil)
        #expect(decode(markdown) == Sem.doc(
            Sem.block("# not a heading", code),
            Sem.block("**not bold** `x` <b>", code),
            Sem.block("> no quote", code)
        ))
    }

    @Test func innerBlankLinesStayAndOuterOnesGo() {
        let markdown = "```swift\n\na\n\n\nb\n\n```"
        #expect(decode(markdown) == Sem.doc(
            Sem.block("a", swift), Sem.block(""), Sem.block(""), Sem.block("b", swift)
        ))
    }

    @Test func emptyOrBlankLanguageIsNil() {
        #expect(decode("```\nx\n```") == Sem.block("x", .codeBlock(language: nil)))
        #expect(decode("~~~   \nx\n~~~") == Sem.block("x", .codeBlock(language: nil)))
    }

    @Test func indentedCodeBlockHasNoLanguage() {
        #expect(decode("p\n\n    let a\n    b") == Sem.doc(
            Sem.block("p"),
            Sem.block("let a", .codeBlock(language: nil)),
            Sem.block("b", .codeBlock(language: nil))
        ))
    }

    @Test func codeInsideAListOrQuoteBecomesTopLevelCode() {
        #expect(decode("- item\n\n  ```\n  x\n  ```") == Sem.doc(
            Sem.block("item", ul0),
            Sem.block("x", .codeBlock(language: nil))
        ))
        #expect(decode("> ```js\n> x\n> ```") == Sem.block("x", .codeBlock(language: "js")))
    }

    @Test func twoFencesInARowKeepTheirLanguages() {
        #expect(decode("```swift\na\n```\n```js\nb\n```") == Sem.doc(
            Sem.block("a", swift),
            Sem.block("b", .codeBlock(language: "js"))
        ))
    }

    @Test func infoStringWithExtraWordsIsTheLanguage() {
        let markdown = "```swift title\nx\n```"
        let expected = Sem.block("x", .codeBlock(language: "swift title"))
        #expect(decode(markdown) == expected)
        #expect(decode(RichTextMarkdown.encode(expected)) == expected)
    }

    @Test func emptyFenceDecodesToNothing() {
        #expect(decode("a\n\n```\n```\n\nb") == Sem.doc(Sem.block("a"), Sem.block("b")))
    }

    // MARK: Content outside the model keeps its text

    @Test func tableRowsBecomeParagraphs() {
        #expect(decode("| a | b |\n|---|---|\n| 1 | 2 |") == Sem.doc(Sem.block("a b"), Sem.block("1 2")))
    }

    @Test func imagesKeepAltTextAndLinksKeepTheirText() {
        #expect(decode("![alt](i.png) [t](https://x.com) <https://a.com>") == Sem.block("alt t https://a.com"))
    }

    @Test func rulesAreDropped() {
        #expect(decode("a\n\n---\n\nb") == Sem.doc(Sem.block("a"), Sem.block("b")))
    }

    @Test func taskListsKeepTheirBracketText() {
        #expect(decode("- [ ] task") == Sem.block("[ ] task", ul0))
    }

    @Test func htmlBlocksKeepTheirTextAndDropTheirTags() {
        #expect(decode("a\n\n<div>\nx\n</div>\n\nb") == Sem.doc(Sem.block("a"), Sem.block("x"), Sem.block("b")))
        #expect(decode("<details>\n<summary>S</summary>\n\nbody\n</details>") == Sem.doc(
            Sem.block("S"), Sem.block("body")
        ))
        #expect(decode("<br>\n\nb") == Sem.block("b"))
    }

    @Test func inlineHTMLTagsAreDroppedAndTheirTextKept() {
        #expect(decode("a <u>b</u> c") == Sem.block("a b c"))
    }

    @Test func codeSpans() {
        #expect(decode("a `b` c") == MD.block(.paragraph, MD.run("a "), MD.run("b", .code), MD.run(" c")))
        #expect(decode("`` a`b ``") == MD.block(.paragraph, MD.run("a`b", .code)))
        #expect(decode("`**x**`") == MD.block(.paragraph, MD.run("**x**", .code)))
    }

    @Test func marksAroundCodeAreDropped() {
        #expect(decode("**a `x` b**") == MD.block(
            .paragraph,
            MD.run("a ", .bold),
            MD.run("x", .code),
            MD.run(" b", .bold)
        ))
        #expect(decode("~~`a`~~") == MD.block(.paragraph, MD.run("a", .code)))
    }
}
