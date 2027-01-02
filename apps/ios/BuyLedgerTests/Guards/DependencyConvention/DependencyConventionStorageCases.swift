//
//  DependencyConventionStorageCases.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/29.
//

/// SwiftData 與 `shared` 靜態屬性規則的違規與合規案例
struct DependencyConventionStorageCases {}

// MARK: - Computed Properties

extension DependencyConventionStorageCases {

    /// SwiftData 規則拒絕的匯入，由 `DependencyConventionScanTests` 彙總
    var swiftDataViolationCases: [DependencyScanViolationCase] {
        [
            DependencyScanViolationCase(
                name: "App 匯入 SwiftData",
                source: "import Foundation\nimport SwiftData",
                relativePath: "Features/Orders/Data/OrderStorage.swift",
                sourceTree: .production,
                rules: [.swiftData],
                expectedLine: 2,
                expectedReference: "import SwiftData",
                expectedReason: "不得匯入 SwiftData，帳本只由共用模組保存"
            ),
            DependencyScanViolationCase(
                name: "App 只匯入 SwiftData 的一個型別",
                source: "internal import struct SwiftData.ModelConfiguration",
                relativePath: "App/LedgerConfiguration.swift",
                sourceTree: .production,
                rules: [.swiftData],
                expectedLine: 1,
                expectedReference: "import struct SwiftData",
                expectedReason: "不得匯入 SwiftData，帳本只由共用模組保存"
            ),
            DependencyScanViolationCase(
                name: "App 匯入 SwiftData 給 SwiftUI 的附加模組",
                source: "import _SwiftData_SwiftUI",
                relativePath: "Features/App/Presentation/Root/RootView.swift",
                sourceTree: .production,
                rules: [.swiftData],
                expectedLine: 1,
                expectedReference: "import _SwiftData_SwiftUI",
                expectedReason: "不得匯入 SwiftData，帳本只由共用模組保存"
            ),
            DependencyScanViolationCase(
                name: "單元測試匯入 SwiftData",
                source: "@testable import SwiftData",
                relativePath: "Support/LedgerTestSupport.swift",
                sourceTree: .unitTests,
                rules: [.swiftData],
                expectedLine: 1,
                expectedReference: "import SwiftData",
                expectedReason: "不得匯入 SwiftData，帳本只由共用模組保存"
            ),
            DependencyScanViolationCase(
                name: "UI 測試匯入 SwiftData",
                source: "import SwiftData",
                relativePath: "Support/LaunchOptions.swift",
                sourceTree: .uiTests,
                rules: [.swiftData],
                expectedLine: 1,
                expectedReference: "import SwiftData",
                expectedReason: "不得匯入 SwiftData，帳本只由共用模組保存"
            ),
        ]
    }

    /// SwiftData 規則應接受的案例，由 `DependencyConventionScanTests` 彙總
    var swiftDataPassingCases: [DependencyScanPassingCase] {
        [
            DependencyScanPassingCase(
                name: "字串與註解內提及匯入 SwiftData",
                source: #"let example = "import SwiftData" // import SwiftData"#,
                relativePath: "Features/App/Presentation/Root/RootView.swift",
                sourceTree: .production,
                rules: [.swiftData]
            ),
            DependencyScanPassingCase(
                name: "匯入名稱相近的共用模組",
                source: "import BuyLedgerSharedData",
                relativePath: "Core/Launch/LedgerLaunchProcedure.swift",
                sourceTree: .production,
                rules: [.swiftData]
            ),
        ]
    }

    /// `shared` 靜態屬性規則拒絕的宣告，由 `DependencyConventionScanTests` 彙總
    var sharedInstanceViolationCases: [DependencyScanViolationCase] {
        [
            DependencyScanViolationCase(
                name: "正式程式碼宣告共用靜態屬性",
                source: "static let shared = UIApplication.shared",
                relativePath: "App/SharedValue.swift",
                sourceTree: .production,
                rules: [.sharedInstance],
                expectedLine: 1,
                expectedReference: "static let shared",
                expectedReason: "App 程式碼不得宣告 shared 靜態屬性"
            ),
        ]
    }

    /// `shared` 靜態屬性規則允許的系統 API 與範圍外宣告，由 `DependencyConventionScanTests` 彙總
    var sharedInstancePassingCases: [DependencyScanPassingCase] {
        [
            DependencyScanPassingCase(
                name: "UIApplication shared 是系統 API",
                source: "UIApplication.shared.open(url)",
                relativePath: "App/OpenURL.swift",
                sourceTree: .production,
                rules: [.sharedInstance]
            ),
            DependencyScanPassingCase(
                name: "測試程式碼可宣告自己的 shared",
                source: "static let shared = Fixture()",
                relativePath: "Mocks/SharedMock.swift",
                sourceTree: .unitTests,
                rules: [.sharedInstance]
            ),
        ]
    }
}
