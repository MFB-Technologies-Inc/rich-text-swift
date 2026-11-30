// BlockStyleTests.swift
// SwiftRichText
//
// This source code is licensed under the MIT License (MIT) found in the
// LICENSE file in the root directory of this source tree.

import Foundation
@testable import RichTextCore
import Testing

struct BlockStyleTests {
    @Test func casesAreDistinct() {
        #expect(BlockStyle.paragraph != BlockStyle.heading(1))
        #expect(BlockStyle.heading(1) != BlockStyle.heading(2))
        #expect(BlockStyle.listItem(.ordered, depth: 0) != BlockStyle.listItem(.unordered, depth: 0))
        #expect(BlockStyle.listItem(.ordered, depth: 0) != BlockStyle.listItem(.ordered, depth: 1))
    }

    @Test func equalCasesMatch() {
        #expect(BlockStyle.heading(3) == BlockStyle.heading(3))
        #expect(BlockStyle.listItem(.unordered, depth: 2) == BlockStyle.listItem(.unordered, depth: 2))
    }

    @Test func codableRoundTrip() throws {
        let values: [BlockStyle] = [.paragraph, .heading(2), .listItem(.ordered, depth: 1)]
        for v in values {
            let data = try JSONEncoder().encode(v)
            let decoded = try JSONDecoder().decode(BlockStyle.self, from: data)
            #expect(decoded == v)
        }
    }

    @Test func listKindRawValues() {
        #expect(ListKind.unordered.rawValue == "unordered")
        #expect(ListKind.ordered.rawValue == "ordered")
    }

    @Test func emptyBlockBetweenCodeLinesOfOneLanguageIsCode() {
        let swift = BlockStyle.codeBlock(language: "swift")
        #expect(BlockStyle.roleOfEmptyBlocks(between: swift, and: swift, count: 1) == swift)
        #expect(BlockStyle.roleOfEmptyBlocks(between: swift, and: .codeBlock(language: nil), count: 1) == nil)
        #expect(BlockStyle.roleOfEmptyBlocks(between: swift, and: .paragraph, count: 1) == nil)
        #expect(BlockStyle.roleOfEmptyBlocks(between: .paragraph, and: .paragraph, count: 1) == nil)
        #expect(BlockStyle.roleOfEmptyBlocks(between: nil, and: swift, count: 1) == nil)
    }

    @Test func runOfEmptyBlocksBetweenCodeLinesIsCode() {
        let swift = BlockStyle.codeBlock(language: "swift")
        #expect(BlockStyle.roleOfEmptyBlocks(between: swift, and: swift, count: 2) == swift)
        #expect(BlockStyle.roleOfEmptyBlocks(between: swift, and: swift, count: 3) == swift)
        #expect(BlockStyle.roleOfEmptyBlocks(between: swift, and: .codeBlock(language: "js"), count: 2) == nil)
    }

    @Test func onlyASingleEmptyBlockBetweenListItemsIsAnItem() {
        let item = BlockStyle.listItem(.unordered, depth: 0)
        #expect(BlockStyle.roleOfEmptyBlocks(between: item, and: item, count: 1) == item)
        #expect(BlockStyle.roleOfEmptyBlocks(between: item, and: item, count: 2) == nil)
    }

    @Test func resolvingEmptyBlocksFillsRunsFromTheirNeighbours() {
        let swift = BlockStyle.codeBlock(language: "swift")
        let item = BlockStyle.listItem(.unordered, depth: 0)
        #expect(BlockStyle.resolvingEmptyBlocks([swift, nil, nil, swift]) == [swift, swift, swift, swift])
        #expect(BlockStyle.resolvingEmptyBlocks([item, nil, item]) == [item, item, item])
        #expect(BlockStyle.resolvingEmptyBlocks([item, nil, nil, item]) == [item, nil, nil, item])
        #expect(BlockStyle.resolvingEmptyBlocks([nil, nil, swift]) == [nil, nil, swift])
        #expect(BlockStyle.resolvingEmptyBlocks([swift, nil, nil]) == [swift, nil, nil])
        #expect(
            BlockStyle.resolvingEmptyBlocks([swift, nil, .codeBlock(language: "js")])
                == [swift, nil, .codeBlock(language: "js")]
        )
        let mixed: [BlockStyle?] = [.paragraph, .heading(1), item]
        #expect(BlockStyle.resolvingEmptyBlocks(mixed) == mixed)
        #expect(BlockStyle.resolvingEmptyBlocks([]).isEmpty)
    }

    @Test func splitResolvesRunsOfEmptyBlocks() {
        func document(_ lines: [(String, BlockStyle)]) -> AttributedString {
            var result = AttributedString()
            for (index, line) in lines.enumerated() {
                if index > 0 {
                    result += AttributedString("\n")
                }
                var piece = AttributedString(line.0)
                if !line.0.isEmpty {
                    piece.blockStyle = line.1
                }
                result += piece
            }
            return result
        }
        let item = BlockStyle.listItem(.unordered, depth: 0)
        let code = BlockStyle.codeBlock(language: nil)
        let list = DocumentBlocks.split(document([("a", item), ("", .paragraph), ("", .paragraph), ("b", item)]))
        #expect(list.map(\.style) == [item, .paragraph, .paragraph, item])
        let lines = DocumentBlocks.split(document([("a", code), ("", .paragraph), ("", .paragraph), ("b", code)]))
        #expect(lines.map(\.style) == [code, code, code, code])
    }

    @Test func isCodeBlock() {
        #expect(BlockStyle.codeBlock(language: nil).isCodeBlock)
        #expect(BlockStyle.codeBlock(language: "js").isCodeBlock)
        #expect(!BlockStyle.paragraph.isCodeBlock)
        #expect(!BlockStyle.listItem(.ordered, depth: 0).isCodeBlock)
    }
}
