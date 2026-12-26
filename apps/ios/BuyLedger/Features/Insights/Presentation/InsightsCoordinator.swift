//
//  InsightsCoordinator.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Observation

/// 分析分頁的 Coordinator：持有分析的共用 Store，把前往其他畫面的要求交給 `AppCoordinator`
@MainActor
@Observable
final class InsightsCoordinator {

    // MARK: - Properties

    /// 分析的共用 Store；資料不能使用時為 `nil`
    private(set) var root: InsightsStoreFactory.Handle?

    /// 建立共用 Store 的工廠
    private let factories: AppStoreFactories

    /// 前往其他畫面
    private let navigate: @MainActor (AppDestination) -> Void

    // MARK: - Init

    /// 建立還沒有共用 Store 的 Coordinator
    ///
    /// - Parameters:
    ///   - factories: 建立共用 Store 的工廠
    ///   - navigate: 前往其他畫面
    init(
        factories: AppStoreFactories,
        navigate: @escaping @MainActor (AppDestination) -> Void
    ) {
        self.factories = factories
        self.navigate = navigate
    }
}

// MARK: - Internal Method

extension InsightsCoordinator {

    /// 資料可以使用了：建立分析的共用 Store；已經有時不重新建立
    func open() {
        guard root == nil else {
            return
        }
        update { root = factories.insights.make() }
    }

    /// 資料不能使用了：關閉分析的共用 Store
    func close() {
        update { root = nil }
    }

    /// 分析分頁顯示在畫面上，離開期間有變更時重新計算
    func tabSelected() {
        root?.host.send(
            SharedPresentation.insights.InsightsIntent.TabVisibilityChanged(isVisible: true)
        )
    }

    /// 分析分頁離開畫面，回來之前不重新計算
    func tabDeselected() {
        root?.host.send(
            SharedPresentation.insights.InsightsIntent.TabVisibilityChanged(isVisible: false)
        )
    }
}

// MARK: - SharedStoreOwner

extension InsightsCoordinator: SharedStoreOwner {

    /// 分析持有的共用 Store
    var sharedStores: SharedStoreList<InsightsViewOutput> {
        guard let root else {
            return SharedStoreList([])
        }
        return SharedStoreList([SharedStoreEntry(root) { $0 }])
    }

    /// 處理分析的輸出
    ///
    /// - Parameter event: 分析的輸出
    func receive(_ event: InsightsViewOutput) {
        switch event {
        case .navigate(let destination):
            navigate(destination)
        }
    }
}
