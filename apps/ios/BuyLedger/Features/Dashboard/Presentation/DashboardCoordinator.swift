//
//  DashboardCoordinator.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Observation

/// 總覽分頁的 Coordinator：持有總覽的共用 Store，把前往其他畫面的要求交給 `AppCoordinator`
@MainActor
@Observable
final class DashboardCoordinator {

    // MARK: - Properties

    /// 總覽的共用 Store；資料不能使用時為 `nil`
    private(set) var root: DashboardStoreFactory.Handle?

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

// MARK: - Computed Properties

extension DashboardCoordinator {

    /// 處理中的訂單數，顯示在訂單分頁的徽章，總覽不在畫面上時也會更新；還沒讀到訂單時為 0
    var activeOrderCount: Int {
        root?.host.viewState.activeOrderCount ?? 0
    }
}

// MARK: - Internal Method

extension DashboardCoordinator {

    /// 資料可以使用了：建立總覽的共用 Store；已經有時不重新建立
    func open() {
        guard root == nil else {
            return
        }
        update { root = factories.dashboard.make() }
    }

    /// 資料不能使用了：關閉總覽的共用 Store
    func close() {
        update { root = nil }
    }

    /// 總覽分頁顯示在畫面上，離開期間有變更時重新計算
    func tabSelected() {
        root?.host.send(
            SharedPresentation.dashboard.DashboardIntent.TabVisibilityChanged(isVisible: true)
        )
    }

    /// 總覽分頁離開畫面，回來之前不重新計算
    func tabDeselected() {
        root?.host.send(
            SharedPresentation.dashboard.DashboardIntent.TabVisibilityChanged(isVisible: false)
        )
    }

    /// 持續接收總覽的狀態，直到呼叫的 `Task` 取消；總覽不在畫面上時徽章才會更新
    func observe() async {
        guard let root else {
            return
        }
        await root.host.observe {
            root.deliverOutputs { output in
                self.receive(output)
            }
        }
    }
}

// MARK: - SharedStoreOwner

extension DashboardCoordinator: SharedStoreOwner {

    /// 總覽持有的共用 Store
    var sharedStores: SharedStoreList<DashboardViewOutput> {
        guard let root else {
            return SharedStoreList([])
        }
        return SharedStoreList([SharedStoreEntry(root) { $0 }])
    }

    /// 處理總覽的輸出
    ///
    /// - Parameter event: 總覽的輸出
    func receive(_ event: DashboardViewOutput) {
        switch event {
        case .navigate(let destination):
            navigate(destination)
        }
    }
}
