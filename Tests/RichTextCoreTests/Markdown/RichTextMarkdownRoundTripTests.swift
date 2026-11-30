// RichTextMarkdownRoundTripTests.swift
// SwiftRichText
//
// This source code is licensed under the MIT License (MIT) found in the
// LICENSE file in the root directory of this source tree.

import Foundation
@testable import RichTextCore
import Testing

struct RichTextMarkdownRoundTripTests {
    private func expectRoundTrip(_ document: AttributedString, sourceLocation: SourceLocation = #_sourceLocation) {
        let markdown = RichTextMarkdown.encode(document)
        let decoded = RichTextMarkdown.decode(markdown)
        #expect(
            decoded == document,
            """
            Markdown: \(markdown.debugDescription)
            expected: \(document.markdownTestDescription)
            decoded:  \(decoded.markdownTestDescription)
            """,
            sourceLocation: sourceLocation
        )
    }

    @Test func blockCases() {
        expectRoundTrip(Sem.block("Hello"))
        expectRoundTrip(Sem.doc(Sem.block("T", .heading(1)), Sem.block("body"), Sem.block("q", .blockquote)))
        expectRoundTrip(Sem.doc(Sem.block("a", .blockquote), Sem.block("b", .blockquote)))
        expectRoundTrip(Sem.doc(
            Sem.block("a", .listItem(.unordered, depth: 0)),
            Sem.block("b", .listItem(.ordered, depth: 1)),
            Sem.block("c", .listItem(.unordered, depth: 2)),
            Sem.block("d", .listItem(.unordered, depth: 0)),
            Sem.block("e", .listItem(.ordered, depth: 0))
        ))
        expectRoundTrip(Sem.doc(
            Sem.block("a", .listItem(.unordered, depth: 0)),
            Sem.block("c", .listItem(.ordered, depth: 2))
        ))
        expectRoundTrip(Sem.block("c", .listItem(.unordered, depth: 2)))
    }

    @Test func softBreakCases() {
        expectRoundTrip(Sem.block("a\u{2028}b"))
        expectRoundTrip(Sem.block("a\u{2028}b", .listItem(.ordered, depth: 0)))
        expectRoundTrip(Sem.block("a\u{2028}b", .listItem(.unordered, depth: 1)))
        expectRoundTrip(Sem.block("a\u{2028}b", .blockquote))
        expectRoundTrip(MD.block(.paragraph, MD.run("a\u{2028}b", .bold)))
    }

    @Test func inlineCases() {
        expectRoundTrip(MD.block(.paragraph, MD.run("ab", .bold), MD.run("c", .bold, .italic), MD.run("d", .italic)))
        expectRoundTrip(MD.block(.paragraph, MD.run("a"), MD.run("\"b\"", .bold, .strikethrough), MD.run("c")))
        expectRoundTrip(MD.block(.paragraph, MD.run("a", .strikethrough, .bold), MD.run("b")))
        expectRoundTrip(MD.block(.heading(2), MD.run("T", .italic), MD.run(" x")))
        // A strikethrough beside a `*` run, which Foundation's parser reads
        // inconsistently.
        expectRoundTrip(MD.block(.paragraph, MD.run("(a)", .bold), MD.run("b", .strikethrough)))
        expectRoundTrip(MD.block(.paragraph, MD.run("a", .strikethrough), MD.run("= q", .italic)))
        expectRoundTrip(MD.block(.paragraph, MD.run("x"), MD.run("\"b\"", .bold, .strikethrough), MD.run("y")))
        // A mid-word opener inside a mark still open.
        expectRoundTrip(MD.block(
            .paragraph,
            MD.run("p", .bold, .italic),
            MD.run(" x", .bold),
            MD.run("q", .bold, .italic)
        ))
        // Italic reopening inside bold, between punctuation (rule of 3).
        expectRoundTrip(MD.block(
            .paragraph,
            MD.run("+", .bold, .italic),
            MD.run(" ~", .bold),
            MD.run("+", .bold, .italic)
        ))
        expectRoundTrip(MD.block(.paragraph, MD.run("a`b", .code), MD.run(" "), MD.run("x", .bold)))
        // Marks beside code: the span's backticks are punctuation.
        expectRoundTrip(MD.block(.paragraph, MD.run("a", .italic), MD.run("b", .code), MD.run("c")))
        expectRoundTrip(MD.block(.paragraph, MD.run("x"), MD.run("a", .code), MD.run("b", .italic), MD.run("y")))
        expectRoundTrip(MD.block(.paragraph, MD.run("(a)", .bold), MD.run("b", .code), MD.run("(c)", .italic)))
        expectRoundTrip(MD.block(.paragraph, MD.run("a", .bold), MD.run("b", .code), MD.run("c", .bold)))
    }

    /// A fence of three or more backticks at the start of a line can't open
    /// a fenced code block: the rest of the line, its info string, holds
    /// backticks too.
    @Test func codeSpansAtLineStart() {
        for style: BlockStyle in [
            .paragraph,
            .listItem(.unordered, depth: 0),
            .listItem(.ordered, depth: 1),
            .blockquote,
            .heading(2),
        ] {
            for code in ["a``b", "```", "~~~", "a"] {
                expectRoundTrip(MD.block(style, MD.run(code, .code)))
                expectRoundTrip(MD.block(style, MD.run(code, .code), MD.run(" x")))
            }
        }
        expectRoundTrip(MD.block(.paragraph, MD.run("x"), MD.run("\u{2028}"), MD.run("a``b", .code)))
        expectRoundTrip(MD.block(.blockquote, MD.run("x"), MD.run("\u{2028}"), MD.run("```", .code)))
        // Code on both sides of a soft break, the break itself plain: the
        // form the editor keeps code in.
        expectRoundTrip(MD.block(.paragraph, MD.run("a", .code), MD.run("\u{2028}"), MD.run("b", .code)))
    }

    @Test func tenItemsKeepTheirChildren() {
        var blocks = (1 ... 12).map { Sem.block("i\($0)", .listItem(.ordered, depth: 0)) }
        blocks.insert(Sem.block("k", .listItem(.unordered, depth: 1)), at: 10)
        expectRoundTrip(blocks.dropFirst().reduce(blocks[0]) { $0 + AttributedString("\n") + $1 })
    }

    private static let literals = [
        "\\", "*", "_", "`", "~", "[", "]", "<", ">", "&", "|", "!", "#", "-", "+", "=", ".",
        "1.", "1)", "---", "***", "___", "~~~", "```", "a*b*c", "a_b_c", "**x**", "~~x~~", "[x](y)",
        "![x](y)", "<b>", "<!-- c -->", "&amp;", "&#42;", "a | b", "# x", "- x", "+ x", "* x", "> x",
        "1. x", "2024) x", "===", "x\\", "\\*", "https://x.com",
    ]

    @Test(arguments: literals)
    func literalTextStaysText(_ text: String) {
        expectRoundTrip(Sem.block(text))
        expectRoundTrip(Sem.block("x " + text))
        expectRoundTrip(Sem.block("x\u{2028}" + text))
        expectRoundTrip(Sem.block(text, .listItem(.unordered, depth: 0)))
        expectRoundTrip(Sem.block(text, .listItem(.ordered, depth: 1)))
        expectRoundTrip(Sem.block(text, .blockquote))
        expectRoundTrip(Sem.block("x " + text, .heading(2)))
        expectRoundTrip(MD.block(.paragraph, MD.run("x "), MD.run(text, .bold), MD.run(" y")))
        expectRoundTrip(MD.block(.paragraph, MD.run("x"), MD.run(text, .italic), MD.run("y")))
        expectRoundTrip(MD.block(.paragraph, MD.run(text, .code)))
        expectRoundTrip(MD.block(.paragraph, MD.run("x"), MD.run(text, .code), MD.run("y")))
        expectRoundTrip(MD.block(.listItem(.unordered, depth: 0), MD.run(text, .code)))
    }

    @Test func codeBlockCases() {
        let swift = BlockStyle.codeBlock(language: "swift")
        let none = BlockStyle.codeBlock(language: nil)
        expectRoundTrip(Sem.block("let a = 1", swift))
        expectRoundTrip(Sem.doc(Sem.block("    indented", none), Sem.block("\ttab\tbed", none)))
        expectRoundTrip(Sem.block("``` and ~~~ and ````", none))
        expectRoundTrip(Sem.block("*a* **b** _c_ # d > e - f <b> \\ & [x](y)", none))
        expectRoundTrip(Sem.block("x", .codeBlock(language: "a`b")))
        expectRoundTrip(Sem.block("   ", none))
        expectRoundTrip(Sem.doc(Sem.block("a", swift), Sem.block("b", .codeBlock(language: "js"))))
        expectRoundTrip(Sem.doc(Sem.block("a", swift), Sem.block(""), Sem.block(""), Sem.block("b", swift)))
        expectRoundTrip(Sem.doc(
            Sem.block("T", .heading(1)),
            Sem.block("x", swift),
            Sem.block("i", .listItem(.ordered, depth: 0)),
            Sem.block("y", none),
            Sem.block("q", .blockquote)
        ))
    }

    /// A non-empty paragraph keeps two same-language code blocks apart.
    @Test func paragraphSeparatesCodeBlocks() {
        let swift = BlockStyle.codeBlock(language: "swift")
        expectRoundTrip(Sem.doc(Sem.block("a", swift), Sem.block("p"), Sem.block("b", swift)))
    }

    /// Only an empty block between two same-language code blocks makes them
    /// one: an empty block there *is* a blank code line (the list rule).
    @Test func emptyBlockBetweenSameLanguageCodeJoinsThem() {
        let swift = BlockStyle.codeBlock(language: "swift")
        let doc = Sem.doc(Sem.block("a", swift), Sem.block(""), Sem.block("b", swift))
        #expect(RichTextMarkdown.encode(doc) == "```swift\na\n\nb\n```")
    }

    /// A run of empty blocks there is a run of blank code lines.
    @Test func runOfEmptyBlocksBetweenSameLanguageCodeJoinsThem() {
        let swift = BlockStyle.codeBlock(language: "swift")
        let doc = Sem.doc(Sem.block("a", swift), Sem.block(""), Sem.block(""), Sem.block("b", swift))
        #expect(RichTextMarkdown.encode(doc) == "```swift\na\n\n\nb\n```")
    }

    @Test func headingKeepsTrailingHashes() {
        expectRoundTrip(Sem.block("Title #", .heading(1)))
    }

    @Test func canonicalMarkdownIsIdempotent() {
        for markdown in [
            "# Title\n\nBody with **bold**, *italic* and ~~strike~~.",
            "- a\n  - b\n    1. c\n- d",
            "1. one\n2. two",
            "> quote\\\n> more",
            "***a**b*",
            "Use `x` and ``a`b`` here.",
            "```swift\nlet a = 1\n\n  b\n```",
            "````\n```\n````",
        ] {
            #expect(RichTextMarkdown.encode(RichTextMarkdown.decode(markdown)) == markdown)
        }
    }

    /// Seeded random documents in canonical form, to catch the interactions
    /// hand-picked cases miss: marks next to punctuation, breaks, nesting.
    @Test func generatedDocumentsRoundTrip() {
        var random = SplitMix64(seed: 42)
        for _ in 0 ..< 2000 {
            expectRoundTrip(Self.randomDocument(&random))
        }
    }

    private static let words = [
        "a", "Bc", "x1", "é", "\"q\"", "(p)", "*", "**", "_", "#", "1.", "2)", "-", "+", ">", "=",
        "~", "~~", "`", "[l]", "<t>", "&amp;", "a|b", "\\", "!", "a-b", "--", "***", "x.", "9",
        "😀", "→", "€", "©", "a\u{00A0}b", "(😀)",
    ]

    private static func randomDocument(_ random: inout SplitMix64) -> AttributedString {
        var document = AttributedString()
        var depth = -1
        var previousStyle: BlockStyle?
        for index in 0 ..< random.next(1 ... 6) {
            let style: BlockStyle
            switch random.next(0 ... 6) {
            case 0:
                style = .heading(random.next(1 ... 3))
                depth = -1
            case 1:
                style = .blockquote
                depth = -1
            case 2, 3:
                depth = min(depth + 2, random.next(0 ... 3))
                style = .listItem(random.next(0 ... 1) == 0 ? .ordered : .unordered, depth: depth)
            case 6:
                style = .codeBlock(language: random.next(0 ... 1) == 0 ? nil : "swift")
                depth = -1
            default:
                style = .paragraph
                depth = -1
            }
            if index > 0 {
                // Empty blocks between two equal code roles are blank code
                // lines.
                if style.isCodeBlock, style == previousStyle, random.next(0 ... 2) == 0 {
                    for _ in 0 ..< random.next(1 ... 2) {
                        document += AttributedString("\n")
                    }
                }
                document += AttributedString("\n")
            }
            document += randomBlock(&random, style: style)
            previousStyle = style
        }
        return document
    }

    private static func randomBlock(_ random: inout SplitMix64, style: BlockStyle) -> AttributedString {
        var isHeading = false
        if case .heading = style {
            isHeading = true
        }
        if style.isCodeBlock {
            // Code carries no marks and no soft breaks.
            let text = (0 ..< random.next(1 ... 3))
                .map { _ in words[random.next(0 ... words.count - 1)] }
                .joined(separator: " ")
            var code = AttributedString((random.next(0 ... 3) == 0 ? "  " : "") + text)
            code.blockStyle = style
            return code
        }
        var block = AttributedString()
        var previousMarks: Set<MD.Mark>?
        for _ in 0 ..< random.next(1 ... 6) {
            var marks = Set<MD.Mark>()
            if random.next(0 ... 5) == 0 {
                // Code carries no other mark.
                marks.insert(.code)
            } else {
                if random.next(0 ... 3) == 0 {
                    marks.insert(.bold)
                }
                if random.next(0 ... 3) == 0 {
                    marks.insert(.italic)
                }
                if random.next(0 ... 4) == 0 {
                    marks.insert(.strikethrough)
                }
            }
            if let previousMarks {
                let gapMarks = marks.contains(.code) || previousMarks.contains(.code)
                    ? [] : previousMarks.intersection(marks)
                // A gap carries only the marks on both sides, so no mark
                // starts or ends on whitespace, and none beside code. No gap
                // at all puts a mark boundary mid-word, next to whatever the
                // words end with.
                switch random.next(0 ... 5) {
                case 0 where !isHeading:
                    block += MD.run("\u{2028}", marks: gapMarks)
                case 1:
                    break
                default:
                    block += MD.run(" ", marks: gapMarks)
                }
            }
            block += MD.run(words[random.next(0 ... words.count - 1)], marks: marks)
            previousMarks = marks
        }
        block.blockStyle = style
        return block
    }
}
