//
//  AppStoreFactories.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared

/// 建立各畫面共用 Store 的工廠，依分頁分組，每個分頁的 Coordinator 只取得自己的一組
struct AppStoreFactories: Sendable {

    // MARK: - Properties

    /// 總覽分頁
    var dashboard: DashboardStoreFactory

    /// 訂單分頁
    var orders: OrdersStoreFactories

    /// 開團分頁
    var campaigns: CampaignsStoreFactories

    /// 分析分頁
    var insights: InsightsStoreFactory

    /// 更多分頁
    var more: MoreStoreFactories
}

// MARK: - Init

/// 寫在 extension 才能保留合成的 memberwise init
extension AppStoreFactories {

    /// 以共用物件建立正式使用的一份，每個畫面都使用同一個共用資料庫
    ///
    /// - Parameter environment: App 的共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(
            dashboard: DashboardStoreFactory(environment: environment),
            orders: OrdersStoreFactories(environment: environment),
            campaigns: CampaignsStoreFactories(environment: environment),
            insights: InsightsStoreFactory(environment: environment),
            more: MoreStoreFactories(environment: environment)
        )
    }
}

// MARK: - Computed Properties

#if DEBUG

extension AppStoreFactories {

    /// Preview 使用的一份，每個畫面都是固定內容
    static var previewValue: Self {
        Self(
            dashboard: .previewValue,
            orders: .previewValue,
            campaigns: .previewValue,
            insights: .previewValue,
            more: .previewValue
        )
    }
}

#endif
