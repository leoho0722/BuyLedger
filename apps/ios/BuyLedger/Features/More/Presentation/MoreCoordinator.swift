//
//  MoreCoordinator.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Observation
import SwiftUI

/// 更多分頁的 Coordinator：決定目前開啟的工具，以及設定頁之上的資料遷移狀態頁
@MainActor
@Observable
final class MoreCoordinator {

    // MARK: - Properties

    /// 目前開啟的工具，同一時間最多一個
    private(set) var path: [Route] = []

    /// 設定頁之上是否推入了資料遷移狀態頁
    private(set) var isMigrationStatusPresented = false

    /// 資料遷移狀態頁的模型；第一次推入時建立，返回設定頁時保留，離開設定頁時清空
    private(set) var migrationStatus: MigrationStatusModel?

    /// 建立共用 Store 的工廠
    private let factories: AppStoreFactories

    /// 設定頁顯示的 App 版本
    private let appVersion: String

    /// 取得裝置上舊資料的狀態，決定設定頁有沒有資料遷移狀態頁的入口
    private let legacyData: @MainActor () -> LegacyDataState

    /// 建立資料遷移狀態頁的模型
    private let makeMigrationStatusModel: @MainActor () -> MigrationStatusModel

    /// 前往更多分頁以外的畫面
    private let navigate: @MainActor (AppDestination) -> Void

    /// 使用者在設定頁改了偏好
    private let preferencesChanged: @MainActor (SettingsSnapshot) -> Void

    // MARK: - Init

    /// 建立沒有開啟任何工具的 Coordinator
    ///
    /// - Parameters:
    ///   - factories: 建立共用 Store 的工廠
    ///   - appVersion: 設定頁顯示的 App 版本
    ///   - legacyData: 取得裝置上舊資料的狀態
    ///   - makeMigrationStatusModel: 建立資料遷移狀態頁的模型
    ///   - navigate: 前往更多分頁以外的畫面
    ///   - preferencesChanged: 使用者在設定頁改了偏好
    init(
        factories: AppStoreFactories,
        appVersion: String,
        legacyData: @escaping @MainActor () -> LegacyDataState,
        makeMigrationStatusModel: @escaping @MainActor () -> MigrationStatusModel,
        navigate: @escaping @MainActor (AppDestination) -> Void,
        preferencesChanged: @escaping @MainActor (SettingsSnapshot) -> Void
    ) {
        self.factories = factories
        self.appVersion = appVersion
        self.legacyData = legacyData
        self.makeMigrationStatusModel = makeMigrationStatusModel
        self.navigate = navigate
        self.preferencesChanged = preferencesChanged
    }
}

// MARK: - Nested Types

extension MoreCoordinator {

    /// 更多分頁的入口，五種主檔各一個；商品類別與對帳狀態共用同一種管理畫面
    enum Entry: Hashable, CaseIterable {

        /// 匯率工具
        case fx

        /// 客戶名單
        case customers

        /// 報價試算
        case quote

        /// 訂單來源主檔
        case orderSources

        /// 商品類別主檔
        case categories

        /// 付款方式主檔
        case paymentMethods

        /// 費用項目主檔
        case feeItems

        /// 對帳狀態主檔
        case reconciliationStatuses

        /// 設定
        case settings
    }

    /// 更多分頁可以開啟的工具，各自持有共用 Store，每次開啟都重新建立
    enum Route: Hashable {

        /// 匯率工具
        ///
        /// - Parameter handle: 匯率頁的共用 Store
        case fx(FxStoreFactory.Handle)

        /// 客戶名單
        ///
        /// - Parameter handle: 客戶頁的共用 Store
        case customers(CustomersStoreFactory.Handle)

        /// 報價試算
        ///
        /// - Parameter handle: 報價頁的共用 Store
        case quote(QuoteStoreFactory.Handle)

        /// 訂單來源的管理
        ///
        /// - Parameter handle: 訂單來源管理頁的共用 Store
        case orderSources(OrderSourceManagementStoreFactory.Handle)

        /// 商品類別的管理
        ///
        /// - Parameter handle: 主檔管理頁的共用 Store
        case categories(LookupManagementStoreFactory.Handle)

        /// 付款方式的管理
        ///
        /// - Parameter handle: 付款方式管理頁的共用 Store
        case paymentMethods(PaymentMethodManagementStoreFactory.Handle)

        /// 費用項目的管理
        ///
        /// - Parameter handle: 費用項目管理頁的共用 Store
        case feeItems(FeeItemManagementStoreFactory.Handle)

        /// 對帳狀態的管理，和商品類別共用同一種畫面
        ///
        /// - Parameter handle: 主檔管理頁的共用 Store
        case reconciliationStatuses(LookupManagementStoreFactory.Handle)

        /// 設定
        ///
        /// - Parameter handle: 設定頁的共用 Store
        case settings(SettingsStoreFactory.Handle)
    }

    /// 共用 Store 的輸出；沒有列出的工具沒有輸出
    enum Event: Equatable, Sendable {

        /// 客戶頁的輸出
        ///
        /// - Parameter output: 要處理的輸出
        case customers(CustomersViewOutput)

        /// 設定頁的輸出
        ///
        /// - Parameter output: 要處理的輸出
        case settings(SettingsViewOutput)
    }
}

// MARK: - Computed Properties

extension MoreCoordinator {

    /// 目前工具對應的入口；沒有開啟工具時為 `nil`
    var currentEntry: Entry? {
        path.last?.entry
    }

    /// 是否有目前工具的 sheet、alert 或確認框正在呈現
    var isPresentingModal: Bool {
        sharedStores.isPresentingModal
    }
}

extension MoreCoordinator.Route {

    /// 開啟這個工具的入口
    var entry: MoreCoordinator.Entry {
        switch self {
        case .fx:
            .fx

        case .customers:
            .customers

        case .quote:
            .quote

        case .orderSources:
            .orderSources

        case .categories:
            .categories

        case .paymentMethods:
            .paymentMethods

        case .feeItems:
            .feeItems

        case .reconciliationStatuses:
            .reconciliationStatuses

        case .settings:
            .settings
        }
    }

    /// 識別值，和持有的共用 Store 相同；同一個工具重新開啟後就不同
    var id: ObjectIdentifier {
        switch self {
        case .fx(let handle):
            handle.id

        case .customers(let handle):
            handle.id

        case .quote(let handle):
            handle.id

        case .orderSources(let handle):
            handle.id

        case .categories(let handle), .reconciliationStatuses(let handle):
            handle.id

        case .paymentMethods(let handle):
            handle.id

        case .feeItems(let handle):
            handle.id

        case .settings(let handle):
            handle.id
        }
    }
}

// MARK: - Internal Method

extension MoreCoordinator {

    /// 使用者選取入口，或系統返回入口清單
    ///
    /// - Parameter entry: 選取的入口；離開目前工具時為 `nil`
    func select(_ entry: Entry?) {
        guard let entry else {
            popToRoot()
            return
        }
        open(entry)
    }

    /// 開啟入口對應的工具；同一個工具已經開著時不動，其他工具會被取代
    ///
    /// - Parameter entry: 要開啟的入口
    func open(_ entry: Entry) {
        guard currentEntry != entry else {
            return
        }
        let route = makeRoute(for: entry)
        resetMigrationStatus()
        update { path = [route] }
    }

    /// 離開目前的工具，回到入口清單
    func popToRoot() {
        resetMigrationStatus()
        update { path = [] }
    }

    /// 開啟設定頁；它之上的資料遷移狀態頁會收起，已經開著時沿用原本的設定頁
    func showSettings() {
        open(.settings)
        dismissMigrationStatus()
    }

    /// 開啟設定頁並在它之上推入資料遷移狀態頁；已經開著時沿用原本的設定頁
    func showMigrationStatus() {
        open(.settings)
        if migrationStatus == nil {
            migrationStatus = makeMigrationStatusModel()
        }
        isMigrationStatusPresented = true
    }

    /// 從資料遷移狀態頁返回設定頁；內容保留到離開設定頁
    func dismissMigrationStatus() {
        isMigrationStatusPresented = false
    }

    /// 使用者在設定頁推入子頁：請設定頁的共用 Store 決定，再由它輸出的目的地推入
    func requestMigrationStatus() {
        guard case .settings(let handle) = path.last else {
            return
        }
        handle.host.send(SharedPresentation.settings.SettingsIntent.MigrationStatusTapped.shared)
        handle.deliverOutputs { receive(.settings($0)) }
    }
}

// MARK: - Destinations

extension MoreCoordinator {

    /// 產生工具要顯示的畫面；設定頁會推入子頁，有自己的導覽堆疊
    ///
    /// - Parameter route: 要顯示的工具
    /// - Returns: 工具與它的導覽堆疊
    @ViewBuilder
    func destination(for route: Route) -> some View {
        switch route {
        case .fx(let handle):
            NavigationStack {
                container(for: handle) { host, send in
                    FxView(host: host, send: send)
                }
            }

        case .customers(let handle):
            NavigationStack {
                SharedStoreContainerView(handle: handle) { output in
                    self.receive(.customers(output))
                } content: { host, send in
                    CustomersView(viewState: host.viewState, send: send)
                }
            }

        case .quote(let handle):
            NavigationStack {
                container(for: handle) { host, send in
                    QuoteView(host: host, send: send)
                }
            }

        case .orderSources(let handle):
            NavigationStack {
                container(for: handle) { host, send in
                    OrderSourceManagementView(viewState: host.viewState, send: send)
                }
            }

        case .categories(let handle):
            NavigationStack {
                container(for: handle) { host, send in
                    LookupManagementView(kind: .category, viewState: host.viewState, send: send)
                }
            }

        case .paymentMethods(let handle):
            NavigationStack {
                container(for: handle) { host, send in
                    PaymentMethodManagementView(viewState: host.viewState, send: send)
                }
            }

        case .feeItems(let handle):
            NavigationStack {
                container(for: handle) { host, send in
                    FeeItemManagementView(viewState: host.viewState, send: send)
                }
            }

        case .reconciliationStatuses(let handle):
            NavigationStack {
                container(for: handle) { host, send in
                    LookupManagementView(
                        kind: .reconciliationStatus,
                        viewState: host.viewState,
                        send: send
                    )
                }
            }

        case .settings(let handle):
            settingsNavigation(for: handle)
        }
    }

    /// 產生主檔管理工具的表單與提示，其他工具沒有內容
    ///
    /// 和工具的畫面分開，才能掛在分欄層
    ///
    /// - Parameter route: 目前的工具
    /// - Returns: 只負責呈現表單與提示的畫面
    @ViewBuilder
    func lookupPresentations(for route: Route) -> some View {
        switch route {
        case .orderSources(let handle):
            container(for: handle) { host, send in
                OrderSourceManagementPresentations(host: host, send: send)
            }

        case .categories(let handle):
            container(for: handle) { host, send in
                LookupManagementPresentations(kind: .category, host: host, send: send)
            }

        case .paymentMethods(let handle):
            container(for: handle) { host, send in
                PaymentMethodManagementPresentations(host: host, send: send)
            }

        case .feeItems(let handle):
            container(for: handle) { host, send in
                FeeItemManagementPresentations(host: host, send: send)
            }

        case .reconciliationStatuses(let handle):
            container(for: handle) { host, send in
                LookupManagementPresentations(kind: .reconciliationStatus, host: host, send: send)
            }

        case .customers, .fx, .quote, .settings:
            EmptyView()
        }
    }
}

// MARK: - SharedStoreOwner

extension MoreCoordinator: SharedStoreOwner {

    /// 目前工具持有的共用 Store
    var sharedStores: SharedStoreList<Event> {
        SharedStoreList(path.map { entry(of: $0) })
    }

    /// 處理共用 Store 的輸出，所有輸出只在這裡解讀
    ///
    /// - Parameter event: 要處理的輸出
    func receive(_ event: Event) {
        switch event {
        case .customers(.navigate(let destination)):
            navigate(destination)

        case .settings(.navigate(let destination)):
            guard currentEntry == .settings else {
                // 離開設定頁時補送的要求，不把使用者帶回來
                return
            }
            navigate(destination)

        case .settings(.preferencesChanged(let snapshot)):
            preferencesChanged(snapshot)
        }
    }
}

// MARK: - Private Method

private extension MoreCoordinator {

    /// 顯示沒有輸出的共用 Store 的容器
    ///
    /// - Parameters:
    ///   - handle: 要顯示的 Store
    ///   - content: 畫面內容
    /// - Returns: 訂閱狀態的容器
    func container<
        ViewState: SharedViewState,
        Intent: SendableMetatype,
        Content: View
    >(
        for handle: SharedStoreHandle<ViewState, Intent, Never>,
        @ViewBuilder content: @escaping (
            _ host: SharedStoreHost<ViewState, Intent, Never>,
            _ send: @escaping @MainActor (Intent) -> Void
        ) -> Content
    ) -> some View {
        SharedStoreContainerView(handle: handle, onOutput: { _ in }, content: content)
    }

    /// 設定頁與資料遷移狀態頁的導覽堆疊
    ///
    /// 訂閱共用 Store 的容器在堆疊之外，推入子頁時設定頁仍收得到輸出
    ///
    /// - Parameter handle: 設定頁的共用 Store
    /// - Returns: 設定頁與它推入的子頁
    func settingsNavigation(for handle: SettingsStoreFactory.Handle) -> some View {
        SharedStoreContainerView(handle: handle) { output in
            self.receive(.settings(output))
        } content: { host, send in
            NavigationStack(path: self.settingsPath) {
                SettingsView(host: host, send: send)
                    .navigationDestination(for: SettingsView.Route.self) { route in
                        switch route {
                        case .migrationStatus:
                            if let model = self.migrationStatus {
                                MigrationStatusView(model: model)
                            }
                        }
                    }
            }
        }
    }

    /// 設定頁堆疊的綁定：推入時由設定頁的共用 Store 決定，返回時收起狀態頁
    var settingsPath: Binding<[SettingsView.Route]> {
        Binding { [self] in
            isMigrationStatusPresented ? [.migrationStatus] : []
        } set: { [self] path in
            guard path.isEmpty == isMigrationStatusPresented else {
                return
            }
            if path.isEmpty {
                dismissMigrationStatus()
            } else {
                requestMigrationStatus()
            }
        }
    }

    /// 收起資料遷移狀態頁並清空內容
    func resetMigrationStatus() {
        isMigrationStatusPresented = false
        migrationStatus = nil
    }

    /// 建立入口對應的工具與它的共用 Store；只取用這個入口的工廠
    ///
    /// - Parameter entry: 要開啟的入口
    /// - Returns: 持有新的共用 Store 的工具
    func makeRoute(for entry: Entry) -> Route {
        switch entry {
        case .fx:
            .fx(factories.fx.make())

        case .customers:
            .customers(factories.customers.make())

        case .quote:
            .quote(factories.quote.make())

        case .orderSources:
            .orderSources(factories.orderSourceManagement.make())

        case .categories:
            .categories(factories.lookupManagement.make(.category))

        case .paymentMethods:
            .paymentMethods(factories.paymentMethodManagement.make())

        case .feeItems:
            .feeItems(factories.feeItemManagement.make())

        case .reconciliationStatuses:
            .reconciliationStatuses(factories.lookupManagement.make(.reconciliationStatus))

        case .settings:
            .settings(
                factories.settings.make(
                    SettingsStoreFactory.Request(appVersion: appVersion, legacyData: legacyData())
                )
            )
        }
    }

    /// 工具持有的共用 Store
    ///
    /// 逐一列出每種工具，新增工具時編譯器要求在此決定
    ///
    /// - Parameter route: 目前的工具
    /// - Returns: 把輸出轉成事件的項目
    func entry(of route: Route) -> SharedStoreEntry<Event> {
        switch route {
        case .fx(let handle):
            SharedStoreEntry(handle)

        case .customers(let handle):
            SharedStoreEntry(handle) { .customers($0) }

        case .quote(let handle):
            SharedStoreEntry(handle)

        case .orderSources(let handle):
            SharedStoreEntry(handle)

        case .categories(let handle), .reconciliationStatuses(let handle):
            SharedStoreEntry(handle)

        case .paymentMethods(let handle):
            SharedStoreEntry(handle)

        case .feeItems(let handle):
            SharedStoreEntry(handle)

        case .settings(let handle):
            SharedStoreEntry(handle) { .settings($0) }
        }
    }
}
