import Foundation
import Testing

/// Structural audit for the phone's top bars. The owner asked for icon actions
/// instead of the old Cancel/Done/Save/Edit text buttons; this guard keeps a
/// later screen from quietly reintroducing the text-only pattern.
struct ToolbarIconAuditTests {
    private var repositoryRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private var forbiddenToolbarText: [String] {
        [
            "Button(\"Cancel\")",
            "Button(\"Done\")",
            "Button(\"Save\")",
            "Button(\"Edit\")",
            "Button(\"Close\")",
            "Button(\"Not now\")",
            "Button(\"Got it\")",
            "Button(\"New\")",
            "Button(\"Exclude\")",
        ]
    }

    private let legacyEditButton = #"(?<!CadenceToolbar)EditButton\(\)"#

    @Test func topBarsUseIconsForStandardActions() throws {
        let sources = repositoryRoot.appendingPathComponent("Cadence/Cadence")
        let enumerator = try #require(FileManager.default.enumerator(
            at: sources, includingPropertiesForKeys: nil))
        var checked = 0
        for case let url as URL in enumerator where url.pathExtension == "swift" {
            let text = try String(contentsOf: url, encoding: .utf8)
            for block in toolbarBlocks(in: text) {
                checked += 1
                for forbidden in forbiddenToolbarText {
                    #expect(!block.contains(forbidden),
                            "\(url.lastPathComponent) still has \(forbidden) in a top toolbar")
                }
                #expect(block.range(of: legacyEditButton, options: .regularExpression) == nil,
                        "\(url.lastPathComponent) still uses the text-only EditButton in a top toolbar")
            }
        }
        #expect(checked > 0)
    }

    @Test func newRoutineUsesTheSharedGlassIconGroupWithoutAnExtraEditButton() throws {
        let editor = try String(
            contentsOf: repositoryRoot.appendingPathComponent(
                "Cadence/Cadence/Features/Train/CustomRoutineEditorView.swift"),
            encoding: .utf8)
        #expect(editor.contains("ToolbarItemGroup(placement: .topBarTrailing)"))
        #expect(!editor.contains("CadenceToolbarEditButton"))
        #expect(editor.contains("label: \"Cancel\""))
        #expect(editor.contains("label: \"Save\""))
    }

    /// Returns every `.toolbar { … }` body in a source file using brace
    /// matching. Nested braces (menus/conditionals) are included.
    private func toolbarBlocks(in source: String) -> [String] {
        var blocks: [String] = []
        var search = source.startIndex
        while let range = source.range(of: ".toolbar", range: search..<source.endIndex) {
            var index = range.upperBound
            while index < source.endIndex, source[index].isWhitespace { index = source.index(after: index) }
            guard index < source.endIndex, source[index] == "{" else {
                search = range.upperBound
                continue
            }
            var depth = 0
            var cursor = index
            while cursor < source.endIndex {
                if source[cursor] == "{" { depth += 1 }
                if source[cursor] == "}" {
                    depth -= 1
                    if depth == 0 { break }
                }
                cursor = source.index(after: cursor)
            }
            blocks.append(String(source[index...cursor]))
            search = cursor < source.endIndex ? source.index(after: cursor) : source.endIndex
        }
        return blocks
    }
}
