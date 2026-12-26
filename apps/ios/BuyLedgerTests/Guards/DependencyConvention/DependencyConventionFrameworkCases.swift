//
//  DependencyConventionFrameworkCases.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

/// 已移除套件規則的違規與合規案例
enum DependencyConventionFrameworkCases {}

// MARK: - Computed Properties

extension DependencyConventionFrameworkCases {

    /// 已移除套件規則應拒絕的案例，由 `DependencyConventionScanScenario` 彙總
    static var frameworkViolationCases: [DependencyScanViolationCase] {
        [
            DependencyScanViolationCase(
                name: "App 匯入 ComposableArchitecture",
                source: """
                import Foundation
                import ComposableArchitecture
                """,
                relativePath: "Features/Orders/Presentation/Root/OrdersView.swift",
                sourceTree: .production,
                rules: [.removedFramework],
                expectedLine: 2,
                expectedReference: "ComposableArchitecture",
                expectedReason: "不得使用已移除的套件，依賴由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "設計系統以屬性標記匯入 ComposableArchitecture",
                source: "@preconcurrency import ComposableArchitecture",
                relativePath: "Shared/DesignSystem/Components/BLCard.swift",
                sourceTree: .production,
                rules: [.removedFramework],
                expectedLine: 1,
                expectedReference: "ComposableArchitecture",
                expectedReason: "不得使用已移除的套件，依賴由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "以模組名稱限定型別",
                source: "let store: ComposableArchitecture.StoreOf<Example>",
                relativePath: "Features/Orders/Presentation/Root/OrdersView.swift",
                sourceTree: .production,
                rules: [.removedFramework],
                expectedLine: 1,
                expectedReference: "ComposableArchitecture",
                expectedReason: "不得使用已移除的套件，依賴由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "單元測試匯入 ComposableArchitecture",
                source: "import ComposableArchitecture",
                relativePath: "Features/Orders/OrdersTests.swift",
                sourceTree: .unitTests,
                rules: [.removedFramework],
                expectedLine: 1,
                expectedReference: "ComposableArchitecture",
                expectedReason: "不得使用已移除的套件，依賴由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "App 匯入 Dependencies",
                source: "import Dependencies",
                relativePath: "App/AppLaunchConfigurator.swift",
                sourceTree: .production,
                rules: [.removedFramework],
                expectedLine: 1,
                expectedReference: "import Dependencies",
                expectedReason: "不得使用已移除的套件，依賴由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "單元測試只匯入 Dependencies 的一個型別",
                source: """
                import Foundation
                import struct Dependencies.DependencyValues
                """,
                relativePath: "Support/DependencySupport.swift",
                sourceTree: .unitTests,
                rules: [.removedFramework],
                expectedLine: 2,
                expectedReference: "import struct Dependencies",
                expectedReason: "不得使用已移除的套件，依賴由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "單元測試匯入 Dependencies 的測試模組",
                source: "import DependenciesTestSupport",
                relativePath: "Support/DependencySupport.swift",
                sourceTree: .unitTests,
                rules: [.removedFramework],
                expectedLine: 1,
                expectedReference: "import DependenciesTestSupport",
                expectedReason: "不得使用已移除的套件，依賴由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "UI 測試匯入 Dependencies",
                source: "import Dependencies",
                relativePath: "Support/LaunchSupport.swift",
                sourceTree: .uiTests,
                rules: [.removedFramework],
                expectedLine: 1,
                expectedReference: "import Dependencies",
                expectedReason: "不得使用已移除的套件，依賴由 init 傳入"
            ),
        ]
    }

    /// 已移除套件規則應接受的案例，由 `DependencyConventionScanScenario` 彙總
    static var frameworkPassingCases: [DependencyScanPassingCase] {
        [
            DependencyScanPassingCase(
                name: "巢狀型別可以命名為 Dependencies",
                source: """
                import Foundation
                let dependencies: AppCoordinator.Dependencies
                """,
                relativePath: "App/AppCoordinator.swift",
                sourceTree: .production,
                rules: [.removedFramework]
            ),
            DependencyScanPassingCase(
                name: "名稱只有開頭相同的模組",
                source: "import DependenciesFixture",
                relativePath: "Support/Fixture.swift",
                sourceTree: .unitTests,
                rules: [.removedFramework]
            ),
            DependencyScanPassingCase(
                name: "註解與字串提到套件",
                source: """
                // import ComposableArchitecture
                let name = "import Dependencies"
                """,
                relativePath: "App/AppCoordinator.swift",
                sourceTree: .production,
                rules: [.removedFramework]
            ),
        ]
    }
}
