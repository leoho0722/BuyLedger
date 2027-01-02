//
//  DependencyConventionBoundaryCases.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/29.
//

/// Feature 與 Service 邊界規則的違規與合規案例
struct DependencyConventionBoundaryCases {}

// MARK: - Computed Properties

extension DependencyConventionBoundaryCases {

    /// Feature 與 Service 邊界規則應拒絕的案例，由 `DependencyConventionScanTests` 彙總
    var boundaryViolationCases: [DependencyScanViolationCase] {
        [
            DependencyScanViolationCase(
                name: "Feature 直接開啟帳本",
                source: "init(ledger: KotlinReference<any SharedData.LaunchLedger>) {}",
                relativePath: "Features/Orders/Presentation/Root/OrdersView.swift",
                sourceTree: .production,
                rules: [.featureBoundary],
                expectedLine: 1,
                expectedReference: "LaunchLedger",
                expectedReason: "Feature 不得直接使用資料庫、Client 或 Store"
            ),
            DependencyScanViolationCase(
                name: "Feature 直接使用幣別快取",
                source: "let cache: any CurrencyCacheProtocol",
                relativePath: "Features/Settings/Presentation/Root/SettingsView.swift",
                sourceTree: .production,
                rules: [.featureBoundary],
                expectedLine: 1,
                expectedReference: "CurrencyCacheProtocol",
                expectedReason: "Feature 不得直接使用資料庫、Client 或 Store"
            ),
            DependencyScanViolationCase(
                name: "Feature 直接使用 HTTP client",
                source: "let client: HTTPClient",
                relativePath: "Features/FX/Presentation/Root/FXView.swift",
                sourceTree: .production,
                rules: [.featureBoundary],
                expectedLine: 1,
                expectedReference: "HTTPClient",
                expectedReason: "Feature 不得直接使用資料庫、Client 或 Store"
            ),
            DependencyScanViolationCase(
                name: "Feature 在 DataSomething 目錄使用 Store",
                source: "let store: any UserDefaultsStoreProtocol",
                relativePath: "Features/Orders/DataSomething/OrderPreferences.swift",
                sourceTree: .production,
                rules: [.featureBoundary],
                expectedLine: 1,
                expectedReference: "UserDefaultsStoreProtocol",
                expectedReason: "Feature 不得直接使用資料庫、Client 或 Store"
            ),
            DependencyScanViolationCase(
                name: "Feature Views 目錄中的 Data.swift 讀取 App configuration",
                source: "let store = AppConfigurationStore(bundle: .main)",
                relativePath: "Features/Orders/Views/Data.swift",
                sourceTree: .production,
                rules: [.featureBoundary],
                expectedLine: 1,
                expectedReference: "AppConfigurationStore",
                expectedReason: "Feature 不得直接使用資料庫、Client 或 Store"
            ),
            DependencyScanViolationCase(
                name: "Service 由 init 收到另一個 Service",
                source: """
                extension OrderService {
                    init(settingsService: SettingsService) {}
                }
                """,
                relativePath: "Features/Orders/Data/OrderService.swift",
                sourceTree: .production,
                rules: [.featureBoundary],
                expectedLine: 2,
                expectedReference: "SettingsService",
                expectedReason: "Service 不得使用另一個 Service"
            ),
            DependencyScanViolationCase(
                name: "Service 的擴充檔建立另一個 Service",
                source: "let service = SettingsService(userDefaultsStore: store)",
                relativePath: "Features/Orders/Data/OrderService+Live.swift",
                sourceTree: .production,
                rules: [.featureBoundary],
                expectedLine: 1,
                expectedReference: "SettingsService",
                expectedReason: "Service 不得使用另一個 Service"
            ),
        ]
    }

    /// Feature 與 Service 邊界規則應接受的案例，由 `DependencyConventionScanTests` 彙總
    var boundaryPassingCases: [DependencyScanPassingCase] {
        [
            DependencyScanPassingCase(
                name: "Feature Data 可使用資料庫",
                source: "init(cache: any CurrencyCacheProtocol) {}",
                relativePath: "Features/Orders/Data/OrderService.swift",
                sourceTree: .production,
                rules: [.featureBoundary]
            ),
            DependencyScanPassingCase(
                name: "Service 檔可引用自身",
                source: """
                extension SettingsService {
                    static var previewValue: SettingsService { SettingsService() }
                }
                """,
                relativePath: "Features/Settings/Data/SettingsService.swift",
                sourceTree: .production,
                rules: [.featureBoundary]
            ),
            DependencyScanPassingCase(
                name: "縮寫開頭的 Service 檔可引用自身",
                source: "let service: AISummaryService",
                relativePath: "Features/AISummary/Data/AISummaryService.swift",
                sourceTree: .production,
                rules: [.featureBoundary]
            ),
            DependencyScanPassingCase(
                name: "組裝根可使用資料庫與所有 Service",
                source: """
                let cache: any CurrencyCacheProtocol
                let service: SettingsService
                """,
                relativePath: "App/AppLaunchConfigurator.swift",
                sourceTree: .production,
                rules: [.featureBoundary]
            ),
        ]
    }
}
