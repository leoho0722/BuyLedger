//
//  FeatureCoordinatorReferenceTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

/// `FeatureCoordinatorReferenceScanner` 的守門測試，守住 Feature 只認得自己的 Coordinator
struct FeatureCoordinatorReferenceTests {

    // MARK: - Properties

    /// 正反例使用的檔案，屬於訂單的 Feature
    private let ordersViewPath = "Orders/Presentation/Root/OrdersView.swift"

    /// 正反例共用的宣告：訂單與開團各有自己的 Coordinator
    private let declarations = [
        "Campaigns/Presentation/CampaignsCoordinator.swift": "final class CampaignsCoordinator {}",
        "Orders/Presentation/OrdersCoordinator.swift": "final class OrdersCoordinator {}",
    ]

    /// 驗證訂單的檔案以各種寫法引用開團的 Coordinator 時，回報檔案、行號與型別名稱
    ///
    /// - Parameter source: 訂單檔案的內容
    @Test("環境讀取、屬性、巢狀型別、擴充與字串內插都算引用其他 Feature 的 Coordinator", arguments: [
        "@Environment(CampaignsCoordinator.self) private var coordinator",
        "let coordinator: CampaignsCoordinator",
        "var sheet: Binding<CampaignsCoordinator.Sheet?>",
        "extension CampaignsCoordinator {}",
        #"let name = "\(CampaignsCoordinator.self)""#,
    ])
    func scanResult_引用其他Feature的Coordinator_回報位置(source: String) {
        // Given
        let sources = declarations.merging([ordersViewPath: source]) { $1 }
        let expected = FeatureCoordinatorReferenceScanner.Violation(
            file: "Orders/Presentation/Root/OrdersView.swift",
            line: 1,
            typeName: "CampaignsCoordinator"
        )
        let scanner = FeatureCoordinatorReferenceScanner(sources: SwiftSourceSnapshot())

        // When
        let result = scanner.scanResult(of: sources)

        // Then
        #expect(result.violations == [expected])
    }

    /// 驗證只引用自己的 Coordinator，或只在註解與字串提到別人的時，不回報違規
    ///
    /// - Parameter source: 訂單檔案的內容
    @Test("自己的 Coordinator、註解、字串與沒有在 Feature 宣告的名稱都不算違規", arguments: [
        "@Environment(OrdersCoordinator.self) private var coordinator",
        "/// 前往開團由 `CampaignsCoordinator` 處理",
        "/*\n CampaignsCoordinator\n */",
        #"let name = "CampaignsCoordinator""#,
        "let tests: CampaignsCoordinatorTests",
        "let coordinator: AppCoordinator",
        "final class Coordinator: NSObject {}",
    ])
    func scanResult_沒有引用其他Feature的Coordinator_沒有違規(source: String) {
        // Given
        let sources = declarations.merging([ordersViewPath: source]) { $1 }
        let scanner = FeatureCoordinatorReferenceScanner(sources: SwiftSourceSnapshot())

        // When
        let result = scanner.scanResult(of: sources)

        // Then
        #expect(result.violations.isEmpty)
    }

    /// 驗證同一個檔案引用多處時逐一回報，行號與原始碼一致
    @Test("註解佔用的行也算進行號，同一個檔案的每一處都回報")
    func scanResult_多處引用_依行號回報每一處() {
        // Given
        let sources = declarations.merging([
            ordersViewPath: """
                /* CampaignsCoordinator
                   的說明 */
                let campaigns: CampaignsCoordinator
                let orders: OrdersCoordinator
                let sheet: CampaignsCoordinator.Sheet
                """,
        ]) { $1 }
        let scanner = FeatureCoordinatorReferenceScanner(sources: SwiftSourceSnapshot())

        // When
        let result = scanner.scanResult(of: sources)

        // Then
        #expect(result.scannedFileCount == 3)
        #expect(result.violations.map(\.line) == [3, 5])
    }

    /// 驗證 `Features/` 的正式原始碼都不引用其他 Feature 的 Coordinator，而且掃描得到每個分頁的宣告
    ///
    /// - Throws: 目錄列舉或原始檔讀取失敗時丟出錯誤
    @Test("每個 Feature 只引用自己的 Coordinator")
    func scan_正式原始碼_沒有引用其他Feature的Coordinator() throws {
        // Given
        let expectedOwners = [
            "CampaignsCoordinator": "Campaigns",
            "DashboardCoordinator": "Dashboard",
            "InsightsCoordinator": "Insights",
            "MoreCoordinator": "More",
            "OrdersCoordinator": "Orders",
        ]
        let sources = try GuardSourceSnapshots.strippedApp.get()
        let scanner = FeatureCoordinatorReferenceScanner(
            sources: sources.subdirectory("Features")
        )

        // When
        let result = scanner.scan()

        // Then
        let missingNames = expectedOwners
            .filter { result.owners[$0.key] != $0.value }
            .keys
            .sorted()
            .joined(separator: "、")
        let description = result.violations
            .map { "\($0.file):\($0.line) (\($0.typeName))" }
            .joined(separator: "、")
        #expect(result.scannedFileCount > expectedOwners.count, "Features 目錄掃描檔數不足")
        #expect(missingNames.isEmpty, "掃描不到分頁的 Coordinator 宣告：\(missingNames)")
        #expect(result.violations.isEmpty, "不得引用其他 Feature 的 Coordinator：\(description)")
    }
}
