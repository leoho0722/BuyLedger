//
//  DependencyConventionLexicalCases.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/29.
//

/// 註解、字串與正規表示式中的規則文字不應命中的合規案例
enum DependencyConventionLexicalCases {}

// MARK: - Computed Properties

extension DependencyConventionLexicalCases {

    /// 去除註解、字串與正規表示式中的內容後應通過的案例，由 `DependencyConventionScanScenario` 彙總
    static var lexicalPassingCases: [DependencyScanPassingCase] {
        [
            DependencyScanPassingCase(
                name: "含引號的 regex literal 後接合規程式碼",
                source: #"let pattern = #/"""[\s\S]*?"""|"([^"\\]|\\.)*"/#; let count = 1"#,
                relativePath: "PatternTests.swift",
                sourceTree: .unitTests,
                rules: [.removedFramework]
            ),
            DependencyScanPassingCase(
                name: "註解、字串、插值與多行字串中的規則文字不命中",
                source: ##"""
                /// import ComposableArchitecture
                /* 外層註解
                   /* 巢狀註解 ModelContainer */
                   PersistenceContainer.shared */ // Date()
                let example = "import Dependencies"
                let rawExample = #"Calendar.current"#
                let interpolated = "內容 \(String(describing: "import ComposableArchitecture"))"
                let rawInterpolated = #"內容 \#(String(describing: "BuyLedgerDatabaseProtocol"))"#
                let documentation = """
                import ComposableArchitecture
                ModelContext PersistenceContainer.shared
                static let shared = 1
                """
                let rawDocumentation = #"""
                import Dependencies
                ModelContainer UUID()
                """#
                """##,
                relativePath: "Features/Orders/Presentation/Root/OrdersView.swift",
                sourceTree: .production,
                rules: DependencyScanRule.allCases
            ),
        ]
    }
}
