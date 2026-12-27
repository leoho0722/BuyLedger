//
//  AppCoordinatorSessionTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Testing

@testable import BuyLedger

/// `AppCoordinator` 依啟動階段建立與關閉 Store，以及多個視窗共用一份啟動狀態的單元測試
@MainActor
@Suite(.timeLimit(.hangLimit))
struct AppCoordinatorSessionTests {

    // spectra-scenario: shared-presentation-store / The gate is not ready yet
    /// 驗證資料還不能使用時沒有任何常駐分頁的 Store
    ///
    /// - Parameter phase: 還不能顯示主內容的階段
    @Test(
        "資料還不能使用時不建立任何 Store",
        arguments: [
            AppSessionViewState.Phase.checking,
            .preparing,
            .storeUnavailable(PersistenceFailureViewState(phase: .relaunchRequired)),
        ]
    )
    func init_資料還不能使用_不建立Store(phase: AppSessionViewState.Phase) {
        // Given
        let support = AppCoordinatorTestSupport(session: makeSession(phase: phase))

        // When
        let coordinator = support.openWindow()

        // Then
        #expect(!coordinator.isDataAvailable)
        #expect(residentStoreCloseCounts(of: support) == [[], [], [], []])
    }

    // spectra-scenario: shared-presentation-store / The gate becomes ready twice
    /// 驗證資料可以使用後各建立一個常駐分頁的 Store，之後狀態再改變也不重新建立，工具不預先建立
    @Test("資料可以使用後各建立一個常駐 Store，狀態再改變不重建")
    func session_可以使用之後狀態再改變_各建立一個Store() async {
        // Given
        let support = AppCoordinatorTestSupport(session: makeSession(phase: .preparing))
        let coordinator = support.openWindow()

        // When
        await support.updateSession { $0.phase = .ready }
        await support.updateSession { $0.legacyData = .pendingImport }

        // Then
        #expect(residentStoreCloseCounts(of: support) == [[0], [0], [0], [0]])
        #expect(support.stores.settings.stores.isEmpty)
        #expect(coordinator.more.path.isEmpty)
    }

    /// 驗證資料變成不能使用時由 `AppSession` 直接關閉所有 Store，不需要畫面通知；恢復之後建立新的
    @Test("資料不能使用時關閉所有 Store，恢復後重新建立")
    func session_變成不能使用再恢復_關閉後重新建立() async {
        // Given
        let support = AppCoordinatorTestSupport()
        let coordinator = support.openWindow()
        coordinator.orders.showDetail(of: "A1")
        coordinator.campaigns.showForm(for: nil)
        coordinator.more.open(.customers)

        // When
        await support.updateSession { $0.phase = .checking }
        let closeCounts = residentStoreCloseCounts(of: support)
        await support.updateSession { $0.phase = .ready }

        // Then
        #expect(closeCounts == [[1], [1], [1], [1]])
        #expect(support.stores.orderDetail.closeCounts == [1])
        #expect(support.stores.campaignEditForm.closeCounts == [1])
        #expect(support.stores.customers.closeCounts == [1])
        #expect(residentStoreCloseCounts(of: support) == [[1, 0], [1, 0], [1, 0], [1, 0]])
        #expect(coordinator.orders.path.isEmpty)
        #expect(coordinator.more.path.isEmpty)
    }

    /// 驗證資料不能使用時每個視窗的 Store 都關閉，已經關閉的視窗不再收到通知
    ///
    /// - Throws: 第二個視窗沒有建立客戶頁的 Store 時丟出錯誤
    @Test("資料不能使用時每個視窗都關閉 Store")
    func session_兩個視窗變成不能使用_各自關閉一次() async throws {
        // Given
        let support = AppCoordinatorTestSupport()
        let first = support.openWindow()
        var second: AppCoordinator? = support.openWindow()
        first.more.open(.settings)
        second?.more.open(.customers)
        let customers = try #require(support.stores.customers.stores.first)
        second = nil
        await customers.closed.wait()

        // When
        await support.updateSession { $0.phase = .checking }

        // Then
        #expect(residentStoreCloseCounts(of: support) == [[1, 1], [1, 1], [1, 1], [1, 1]])
        #expect(support.stores.settings.closeCounts == [1])
        #expect(support.stores.customers.closeCounts == [1])
    }

    /// 驗證資料不能使用時，關閉 Store 補送的目的地不會切換分頁或開啟畫面
    @Test("資料不能使用時不前往任何畫面")
    func navigate_資料不能使用_不前往任何畫面() async throws {
        // Given
        let support = AppCoordinatorTestSupport()
        let coordinator = support.openWindow()
        let listStore = try #require(support.stores.orderList.stores.first)
        listStore.emit(.navigate(.campaignForm(campaignID: nil)), .navigate(.settings))

        // When
        await support.updateSession { $0.phase = .checking }
        coordinator.navigate(to: .settings)

        // Then
        #expect(coordinator.selectedTab == .dashboard)
        #expect(coordinator.campaigns.sheet == nil)
        #expect(coordinator.more.path.isEmpty)
        #expect(support.stores.campaignEditForm.requests.isEmpty)
        #expect(support.stores.settings.requests.isEmpty)
    }

    // spectra-scenario: swift-export-interop / A window is closed
    /// 驗證視窗關閉後關閉每個分頁的 Store 並處理還沒取走的輸出：照片要刪除，目的地沒有視窗可以前往
    @Test("視窗關閉後關閉所有 Store，並處理還沒取走的輸出")
    func deinit_表單有還沒取走的輸出_關閉所有Store並刪除照片() async throws {
        // Given
        let discardedPaths = EventLog()
        let discarded = Signal()
        let support = AppCoordinatorTestSupport(
            photoService: PhotoService(
                importPhotos: { _ in
                    PhotoImportResult(photos: [], failedCount: 0)
                },
                discardStagedPhotos: { paths in
                    discardedPaths.append(paths.joined(separator: ","))
                    discarded.send()
                }
            )
        )
        var coordinator: AppCoordinator? = support.openWindow()
        let seed = OrderFormSeed(
            SharedPresentation.orderedit.OrderEditSeed.New(campaignName: nil)
        )
        coordinator?.navigate(to: .orderForm(seed))
        coordinator?.campaigns.showDetail(of: "C1")
        coordinator?.more.open(.customers)
        let list = try #require(support.stores.orderList.stores.first)
        let form = try #require(support.stores.orderEdit.stores.first)
        list.emit(.navigate(.campaignForm(campaignID: nil)))
        form.emit(.stagedPhotosDiscarded(paths: ["photo-1", "photo-2"]))

        // When
        coordinator = nil
        await discarded.wait()

        // Then
        #expect(discardedPaths.events == ["photo-1,photo-2"])
        #expect(residentStoreCloseCounts(of: support) == [[1], [1], [1], [1]])
        #expect(support.stores.orderEdit.closeCounts == [1])
        #expect(support.stores.campaignDetail.closeCounts == [1])
        #expect(support.stores.customers.closeCounts == [1])
        #expect(support.stores.campaignEditForm.requests.isEmpty)
    }

    // spectra-scenario: shared-presentation-store / A second window opens after launch
    /// 驗證開第二個視窗時沿用同一份啟動狀態：不重新準備，也不再要求驗證
    @Test("第二個視窗沿用啟動狀態，不重新準備也不要求驗證")
    func init_第二個視窗_沿用啟動狀態() {
        // Given
        let support = AppCoordinatorTestSupport()
        let first = support.openWindow()

        // When
        let second = support.openWindow()

        // Then
        #expect(first.session === second.session)
        #expect(second.isDataAvailable)
        #expect(!second.session.viewState.showsLockScreen)
        #expect(support.sessionStore.handles.count == 1)
        #expect(support.sessionStore.intents == [.scenePhaseChanged(.inactive)])
        #expect(residentStoreCloseCounts(of: support) == [[0, 0], [0, 0], [0, 0], [0, 0]])
    }

    /// 驗證復原資料庫期間開著兩個視窗，兩邊都停在失敗畫面，不建立任何 Store
    @Test("復原資料庫期間兩個視窗都不建立 Store")
    func session_兩個視窗時復原資料庫_都停在失敗畫面() async {
        // Given
        let support = AppCoordinatorTestSupport(
            session: makeSession(
                phase: .storeUnavailable(
                    PersistenceFailureViewState(isConfirmingRecovery: true)
                )
            )
        )
        let windows = [support.openWindow(), support.openWindow()]
        let availabilityBeforeRecovery = windows.map(\.isDataAvailable)

        // When
        await support.updateSession {
            $0.phase = .storeUnavailable(PersistenceFailureViewState(phase: .relaunchRequired))
        }

        // Then
        #expect(availabilityBeforeRecovery == [false, false])
        #expect(windows.map(\.isDataAvailable) == [false, false])
        #expect(support.sessionStore.handles.count == 1)
        #expect(residentStoreCloseCounts(of: support) == [[], [], [], []])
    }

    // spectra-scenario: shared-presentation-store / One unlock serves every window
    // spectra-scenario: app-lock / Switching between the lock screen and the content keeps a load in progress
    // spectra-scenario: app-lock / Locking in the background and unlocking keeps a load in progress
    /// 驗證解鎖一次後兩個視窗都回到一般介面，鎖定期間兩邊的 Store 都沒有關閉
    @Test("解鎖一次後兩個視窗都回到一般介面")
    func session_兩個視窗鎖定後解鎖一次_都回到一般介面() async {
        // Given
        let support = AppCoordinatorTestSupport()
        let windows = [support.openWindow(), support.openWindow()]
        windows[0].orders.showDetail(of: "A1")
        await support.updateSession { $0.showsLockScreen = true }
        let lockedWindows = windows.map(\.session.viewState.showsLockScreen)

        // When
        await support.updateSession { $0.showsLockScreen = false }

        // Then
        #expect(lockedWindows == [true, true])
        #expect(windows.map(\.session.viewState.showsLockScreen) == [false, false])
        #expect(windows[0].orders.selectedOrderID == "A1")
        #expect(support.stores.orderDetail.closeCounts == [0])
        #expect(residentStoreCloseCounts(of: support) == [[0, 0], [0, 0], [0, 0], [0, 0]])
    }

    // spectra-scenario: shared-presentation-store / Launching with app lock enabled
    /// 驗證啟用鎖定而啟動時先顯示鎖定畫面，主內容的資料仍可以使用
    @Test("啟用鎖定而啟動時先顯示鎖定畫面")
    func session_啟用鎖定而啟動_先顯示鎖定畫面() {
        // Given
        var session = AppSessionViewState.sample
        session.showsLockScreen = true
        let support = AppCoordinatorTestSupport(session: session)

        // When
        let coordinator = support.openWindow()

        // Then
        #expect(coordinator.session.viewState.showsLockScreen)
        #expect(coordinator.isDataAvailable)
        #expect(support.sessionStore.intents == [.scenePhaseChanged(.inactive)])
    }

    // spectra-scenario: shared-presentation-store / Two windows on iPad
    /// 驗證兩個視窗各有自己的表單，關閉其中一個不影響另一個
    @Test("兩個視窗各有自己的表單，關閉一個不影響另一個")
    func present_兩個視窗開啟同一筆訂單的表單_各自關閉() throws {
        // Given
        let support = AppCoordinatorTestSupport()
        let first = support.openWindow()
        let second = support.openWindow()
        let seed = OrderFormSeed(
            SharedPresentation.orderedit.OrderEditSeed.Existing(orderId: "A1")
        )
        first.navigate(to: .orderForm(seed))
        second.navigate(to: .orderForm(seed))
        let firstForm = try #require(support.stores.orderEdit.stores.first).handle

        // When
        first.orders.receive(.edit(.closed, from: firstForm.id))

        // Then
        #expect(first.orders.sheet == nil)
        #expect(second.orders.sheet?.id == support.stores.orderEdit.stores.last?.handle.id)
        #expect(support.stores.orderEdit.closeCounts == [1, 0])
    }

    /// 驗證一個視窗切換分頁與開啟工具，不影響另一個視窗
    @Test("每個視窗有自己的分頁與工具")
    func select_一個視窗切換分頁_不影響另一個視窗() {
        // Given
        let support = AppCoordinatorTestSupport()
        let first = support.openWindow()
        let second = support.openWindow()

        // When
        first.navigate(to: .settings)

        // Then
        #expect(first.selectedTab == .more)
        #expect(second.selectedTab == .dashboard)
        #expect(second.more.path.isEmpty)
    }
}

// MARK: - Private Method

private extension AppCoordinatorSessionTests {

    /// 指定啟動階段的內容，其餘和範例相同
    ///
    /// - Parameter phase: 啟動階段
    /// - Returns: 啟動階段、鎖定與寫入失敗的內容
    func makeSession(phase: AppSessionViewState.Phase) -> AppSessionViewState {
        var session = AppSessionViewState.sample
        session.phase = phase
        return session
    }

    /// 四個常駐分頁的 Store 關閉次數，依總覽、訂單、開團、分析的順序
    ///
    /// - Parameter support: 共用物件的替身
    /// - Returns: 每個分頁依建立順序的關閉次數；還沒建立時為空清單
    func residentStoreCloseCounts(of support: AppCoordinatorTestSupport) -> [[Int]] {
        [
            support.stores.dashboard.closeCounts,
            support.stores.orderList.closeCounts,
            support.stores.campaignList.closeCounts,
            support.stores.insights.closeCounts,
        ]
    }
}
