//
//  AppCoordinator.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation
import Observation

/// 一個視窗的根 Coordinator：持有目前分頁與各分頁的 Coordinator，並解讀前往其他畫面的要求
///
/// 啟動階段、鎖定與寫入失敗讀自所有視窗共用的 `AppSession`，這裡不啟動準備也不要求驗證
@MainActor
@Observable
final class AppCoordinator {

    // MARK: - Properties

    /// 目前分頁，一開始是總覽
    private(set) var selectedTab: RootTab = .dashboard

    /// 正在顯示的寫入失敗通知涵蓋的失敗次數；沒有在顯示時為 `nil`
    private(set) var shownLateFailureCount: Int64?

    /// 總覽分頁
    @ObservationIgnored
    private(set) lazy var dashboard = DashboardCoordinator(
        factory: dependencies.factories.dashboard,
        navigate: { [weak self] in self?.navigate(to: $0) }
    )

    /// 訂單分頁
    @ObservationIgnored
    private(set) lazy var orders = OrdersCoordinator(
        factories: dependencies.factories.orders,
        photoService: dependencies.photoService,
        photoLoader: dependencies.photoLoader,
        navigate: { [weak self] in self?.navigate(to: $0) }
    )

    /// 開團分頁
    @ObservationIgnored
    private(set) lazy var campaigns = CampaignsCoordinator(
        factories: dependencies.factories.campaigns,
        navigate: { [weak self] in self?.navigate(to: $0) }
    )

    /// 分析分頁
    @ObservationIgnored
    private(set) lazy var insights = InsightsCoordinator(
        factory: dependencies.factories.insights,
        navigate: { [weak self] in self?.navigate(to: $0) }
    )

    /// 更多分頁
    @ObservationIgnored
    private(set) lazy var more = MoreCoordinator(
        factories: dependencies.factories.more,
        appVersion: dependencies.appVersion,
        legacyData: { [session = dependencies.session] in
            session.viewState.legacyData
        },
        makeMigrationStatusModel: {
            // 沒有舊資料時設定頁不顯示入口，所以這裡不執行任何工作
            MigrationStatusModel(
                viewState: MigrationStatusViewState(openedFrom: nil),
                migrationService: MigrationService(
                    prepare: { AsyncStream { $0.finish() } },
                    send: { _ in },
                    statuses: { AsyncStream { $0.finish() } },
                    waitUntilIdle: {}
                )
            )
        },
        navigate: { [weak self] in self?.navigate(to: $0) }
    )

    /// 等到可以顯示寫入失敗通知的工作
    @ObservationIgnored
    private(set) var pendingLateFailureNotice: Task<Void, Never>?

    /// 由 App 進入點建立、所有視窗共用的物件
    private let dependencies: Dependencies

    /// 依序關閉各分頁共用 Store 的方式；資料還不能使用過時為空
    ///
    /// 只持有各分頁的 Coordinator，它們不會強參考這個物件
    @ObservationIgnored
    private var closeStores: [@MainActor () -> Void] = []

    // MARK: - Init

    /// 建立 Coordinator；資料可以使用時接著建立常駐分頁的 Store，還不能使用時由 `AppSession` 通知之後才建立
    ///
    /// - Parameter dependencies: 由 App 進入點建立、所有視窗共用的物件
    init(dependencies: Dependencies) {
        self.dependencies = dependencies
        dependencies.session.addWindow(ObjectIdentifier(self)) { [weak self] in
            self?.dataAvailabilityChanged()
        }
        dataAvailabilityChanged()
    }

    /// 視窗已經關閉：不再算是使用中的視窗，並關閉各分頁的共用 Store、處理還沒取走的輸出
    ///
    /// 釋放途中不可以建立 `lazy` 的 Coordinator，也不在 SwiftUI 收起畫面的途中改變它們的狀態，
    /// 所以只交出 `closeStores`，釋放之後才執行；還開著的表單留下的暫存照片由期限清理刪除
    isolated deinit {
        pendingLateFailureNotice?.cancel()
        dependencies.activeWindowTracker.remove(ObjectIdentifier(self))
        dependencies.session.removeWindow(ObjectIdentifier(self))
        Task { @MainActor [closeStores] in
            for close in closeStores {
                close()
            }
        }
    }
}

// MARK: - Nested Types

extension AppCoordinator {

    /// 由 App 進入點建立、交給每個視窗的物件
    struct Dependencies {

        /// 啟動階段、App 鎖定、介面語言與寫入失敗的通知
        let session: AppSession

        /// 建立各畫面共用 Store 的工廠
        let factories: AppStoreFactories

        /// 哪一個視窗正在使用
        let activeWindowTracker: ActiveWindowTracker

        /// 匯入選取的照片
        let photoService: PhotoService

        /// 讀取並核對訂單的照片
        let photoLoader: OrderPhotoLoader

        /// 設定頁顯示的 App 版本
        let appVersion: String

        /// 顯示寫入失敗通知之前等待使用的時鐘
        let clock: any Clock<Duration>
    }

    /// 決定要不要顯示寫入失敗通知的值，任一項改變時重新判斷
    struct LateFailureCondition: Equatable {

        /// 有還沒告知的失敗，沒有鎖定，而且這個視窗正在使用
        let isAllowed: Bool

        /// 目前的失敗次數
        let failureCount: Int64

        /// 是否有 sheet、確認框或其他通知正在呈現
        let isPresentingModal: Bool
    }
}

// MARK: - Computed Properties

extension AppCoordinator {

    /// 啟動階段、App 鎖定與寫入失敗的通知
    var session: AppSession {
        dependencies.session
    }

    /// 目前選用的介面語言
    var language: AppLanguage {
        session.viewState.language
    }

    /// 主內容能不能出現、能不能建立讀取資料庫的 Store；鎖定時仍為 `true`
    var isDataAvailable: Bool {
        session.viewState.isDataAvailable
    }

    /// 這個視窗是否有 sheet、確認框或通知正在呈現，或等前一項關閉後呈現
    var isPresentingModal: Bool {
        dashboard.sharedStores.isPresentingModal || orders.isPresentingModal
            || campaigns.isPresentingModal || insights.sharedStores.isPresentingModal
            || more.isPresentingModal
    }

    /// 決定要不要顯示寫入失敗通知的值
    var lateFailureCondition: LateFailureCondition {
        LateFailureCondition(
            isAllowed: session.viewState.showsLateFailureNotice
                && dependencies.activeWindowTracker.isActive(ObjectIdentifier(self)),
            failureCount: session.viewState.lateFailureCount,
            isPresentingModal: isPresentingModal
        )
    }
}

#if DEBUG

extension AppCoordinator {

    /// Preview 使用的一份：資料可以使用，每個畫面都是固定內容
    static var previewValue: AppCoordinator {
        AppCoordinator(
            dependencies: Dependencies(
                session: AppSession(
                    storeFactory: .previewValue,
                    scenePhase: .active,
                    notifyForeground: {}
                ),
                factories: .previewValue,
                activeWindowTracker: ActiveWindowTracker(),
                photoService: .previewValue,
                photoLoader: OrderPhotoLoader(photosByHash: [:]),
                appVersion: "1.0",
                clock: AppPlatform.previewValue.clock
            )
        )
    }
}

#endif

// MARK: - Internal Method

extension AppCoordinator {

    /// 切換分頁，其他分頁的詳情與工具都留在原地
    ///
    /// - Parameter tab: 要前往的分頁
    func select(_ tab: RootTab) {
        guard selectedTab != tab else {
            return
        }
        leave(selectedTab)
        selectedTab = tab
        enter(tab)
    }

    /// 前往共用畫面要求的目的地，所有目的地只在這裡解讀
    ///
    /// 列出每個種類，新增目的地時編譯器要求在此決定
    ///
    /// - Parameter destination: 要前往的目的地
    func navigate(to destination: AppDestination) {
        guard isDataAvailable else {
            // 關閉 Store 時補送的要求，沒有可以前往的畫面
            return
        }
        switch destination {
        case .ordersOfCustomer(let customerName):
            select(.orders)
            orders.showOrders(ofCustomer: customerName)

        case .ordersOfCategory(let categoryName):
            select(.orders)
            orders.showOrders(ofCategory: categoryName)

        case .orderList:
            select(.orders)

        case .orderDetail(let orderID):
            select(.orders)
            orders.showDetail(of: orderID)

        case .orderForm(let seed):
            select(.orders)
            orders.present(.edit(seed))

        case .orderMerge(let primaryID):
            select(.orders)
            orders.present(.merge(primaryID: primaryID))

        case .campaignList:
            select(.campaigns)

        case .campaignDetail(let campaignID):
            select(.campaigns)
            campaigns.showDetail(of: campaignID)

        case .campaignForm(let campaignID):
            select(.campaigns)
            campaigns.showForm(for: campaignID)

        case .settings:
            select(.more)
            more.showSettings()

        case .migrationStatus:
            select(.more)
            more.showMigrationStatus()
        }
    }

    /// 這個視窗的場景階段改變
    ///
    /// - Parameter scenePhase: 新的場景階段
    func windowPhaseChanged(to scenePhase: AppScenePhase) {
        dependencies.activeWindowTracker.updateScenePhase(
            of: ObjectIdentifier(self),
            to: scenePhase
        )
    }

    /// 顯示、收起或等待寫入失敗通知，`lateFailureCondition` 改變時呼叫
    ///
    /// 沒有其他呈現之後等 1 秒才顯示：關閉動畫還沒結束時不會出現，短時間內的多次失敗也只通知一次
    func updateLateFailureNotice() {
        pendingLateFailureNotice?.cancel()
        pendingLateFailureNotice = nil
        guard lateFailureCondition.isAllowed else {
            shownLateFailureCount = nil
            return
        }
        guard shownLateFailureCount == nil, !lateFailureCondition.isPresentingModal else {
            return
        }
        pendingLateFailureNotice = Task { [weak self, clock = dependencies.clock] in
            try? await clock.sleep(for: .seconds(1))  // 只在取消時丟出，下一行會檢查
            guard !Task.isCancelled else {
                return
            }
            self?.showLateFailureNotice()
        }
    }

    /// 使用者關閉寫入失敗通知；顯示期間又增加的失敗之後再通知一次
    func dismissLateFailureNotice() {
        guard let shownLateFailureCount else {
            return
        }
        self.shownLateFailureCount = nil
        session.send(
            SharedPresentation.session.AppSessionIntent.LateFailureNoticeDismissed(
                shownCount: shownLateFailureCount
            )
        )
        updateLateFailureNotice()
    }
}

// MARK: - Private Method

private extension AppCoordinator {

    /// 資料能不能使用改變了：可以使用時建立常駐分頁的 Store，不能使用時關閉所有 Store
    func dataAvailabilityChanged() {
        guard isDataAvailable else {
            for close in closeStores {
                close()
            }
            return
        }
        dashboard.open()
        orders.open()
        campaigns.open()
        insights.open()
        for tab in RootTab.allCases where tab != selectedTab {
            leave(tab)
        }
        closeStores = [
            dashboard.close,
            orders.close,
            campaigns.close,
            insights.close,
            more.popToRoot,
        ]
    }

    /// 告知分頁它顯示在畫面上
    ///
    /// - Parameter tab: 顯示的分頁
    func enter(_ tab: RootTab) {
        switch tab {
        case .dashboard:
            dashboard.tabSelected()

        case .orders:
            orders.tabSelected()

        case .campaigns:
            campaigns.tabSelected()

        case .insights:
            insights.tabSelected()

        case .more:
            break
        }
    }

    /// 告知分頁它離開畫面
    ///
    /// - Parameter tab: 離開的分頁
    func leave(_ tab: RootTab) {
        switch tab {
        case .dashboard:
            dashboard.tabDeselected()

        case .orders:
            orders.tabDeselected()

        case .campaigns:
            campaigns.tabDeselected()

        case .insights:
            insights.tabDeselected()

        case .more:
            break
        }
    }

    /// 等待結束，條件仍成立時顯示通知
    func showLateFailureNotice() {
        let condition = lateFailureCondition
        guard condition.isAllowed, !condition.isPresentingModal else {
            return
        }
        shownLateFailureCount = condition.failureCount
    }
}
