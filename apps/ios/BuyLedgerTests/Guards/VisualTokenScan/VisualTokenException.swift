//
//  VisualTokenException.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

/// 還可以寫死視覺數值的檔案；套用 LeoKit 的提交要把自己的檔案移除
struct VisualTokenException: Equatable, Sendable {

    // MARK: - Properties

    /// 相對於 `Features/` 的檔案路徑
    let file: String

    /// 可以寫死的理由
    let reason: String

    /// 移除這一項的 change
    let removedBy: String
}

// MARK: - Internal Method

extension VisualTokenException {

    /// 建立還沒套用 LeoKit 的檔案清單
    ///
    /// - Returns: 每個檔案一項，依移除它的 change 排列
    static func makePendingAdoptions() -> [VisualTokenException] {
        let pending = [
            "10-migrate-leaf-features": [
                "AISummary/Presentation/Root/AISummaryView.swift",
                "Dashboard/Presentation/Root/Views/DashboardKPITile.swift",
                "Dashboard/Presentation/Root/Views/DashboardOngoingCampaignsSection.swift",
                "Dashboard/Presentation/Root/Views/DashboardRecentOrdersSection.swift",
                "Dashboard/Presentation/Root/Views/DashboardView.swift",
                "FX/Presentation/Root/FxRatesList.swift",
                "Insights/Presentation/Root/Views/InsightsCategoryCard.swift",
                "Insights/Presentation/Root/Views/InsightsCostStructureCard.swift",
                "Insights/Presentation/Root/Views/InsightsHeatmapCard.swift",
                "Quote/Presentation/Root/QuoteBreakdownCard.swift",
            ],
            "11-migrate-lookups-campaigns": [
                "Campaigns/Presentation/CampaignDetail/CampaignDetailDistributionSection.swift",
                "Campaigns/Presentation/CampaignList/Views/CampaignSectionList.swift",
                "Lookups/Presentation/Components/LookupItemRow.swift",
            ],
            "12-migrate-orders-and-app-coordinator": [
                "App/Presentation/AppLock/AppLockView.swift",
                "App/Presentation/PersistenceFailure/PersistenceFailureView.swift",
                "App/Presentation/Root/RootNavigationLayout.swift",
                "Orders/Presentation/Components/OrderCategorySearchRow.swift",
                "Orders/Presentation/OrderDetail/Views/OrderDetailCostView.swift",
                "Orders/Presentation/OrderDetail/Views/OrderDetailItemsView.swift",
                "Orders/Presentation/OrderEditPhotos/OrderEditPhotosSection.swift",
                "Orders/Presentation/OrderList/Views/OrdersCompactListView.swift",
                "Orders/Presentation/Root/Views/OrdersRegularListColumn.swift",
            ],
        ]
        return pending
            .sorted { $0.key < $1.key }
            .flatMap { change, files in
                files.map {
                    VisualTokenException(file: $0, reason: "還沒套用 LeoKit", removedBy: change)
                }
            }
    }
}
