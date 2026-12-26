//
//  OrdersFeatureDetailTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/9.
//

import ComposableArchitecture
import Testing

@testable import BuyLedger

/// `OrdersFeature` 的單元測試，以 `TestStore` 驗證詳情路徑與寫入結果同步
@MainActor
@Suite(.dependencies(LedgerChangeClient.keepUnchanged))
struct OrdersFeatureDetailTests {

    /// 驗證在刪除確認框確認後，容器等寫入功能回報刪除成功才移除該訂單的詳情路徑
    @Test
    func presentation_刪除目前詳情訂單_清空詳情路徑() async {
        // Given
        var initial = OrdersFeature.State(orders: [LedgerOrder.fixture(id: "A")])
        initial.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        initial.detail.showDetail(orderID: "A")
        initial.presentation.destination = .alert(
            OrdersPresentationFeatureTestSupport.deletionConfirmation(
                orderID: "A",
                customerName: "測試客戶"
            )
        )
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        } withDependencies: {
            $0.orderService.removeOrder = { _ in
            }
        }

        // When
        await store.send(.presentation(.destination(.presented(.alert(.confirmDelete("A")))))) {
            $0.presentation.destination = nil
        }

        // Then
        await store.receive(\.presentation.delegate.deleteConfirmed, "A") {
            $0.$orders.withLock {
                $0 = []
            }
        }
        await store.receive(\.writes.deleteRequested) {
            $0.writes.pendingWriteCounts = ["A": 1]
        }
        await store.receive(\.writes.deleteResponse) {
            $0.writes.pendingWriteCounts = [:]
        }
        await store.receive(\.writes.delegate.deleted, "A") {
            $0.detail.path.removeAll()
        }
        #expect(store.state.detail.path.isEmpty)
    }

    /// 驗證寫入功能回報目前詳情的訂單 A 已刪除時，即使清單還有 B，容器也只清空詳情、不改顯示 B
    @Test
    func writes_刪除目前詳情訂單且仍有其他訂單_清空路徑() async {
        // Given
        var initial = OrdersFeature.State(orders: [
            LedgerOrder.fixture(id: "A"),
            LedgerOrder.fixture(id: "B"),
        ])
        initial.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        initial.detail.showDetail(orderID: "A")
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(.writes(.deleteResponse(id: "A", result: .success(())))) {
            $0.$orders.withLock {
                $0.removeAll {
                    $0.id == "A"
                }
            }
        }

        // Then
        await store.receive(\.writes.delegate.deleted, "A") {
            $0.detail.path.removeAll()
        }
        #expect(store.state.detail.path.isEmpty)
    }

    /// 驗證刪除最後推入的那筆訂單時，只移除它的詳情，更早推入的詳情維持原樣
    @Test
    func writes_刪除堆疊後方訂單_保留前方詳情識別值() async {
        // Given
        var initial = OrdersFeature.State(orders: [
            LedgerOrder.fixture(id: "A"),
            LedgerOrder.fixture(id: "B"),
        ])
        initial.detail.path.append(
            .detail(OrderDetailFeature.State(orderID: "A", orders: SharedReader(initial.$orders)))
        )
        initial.detail.path.append(
            .detail(OrderDetailFeature.State(orderID: "B", orders: SharedReader(initial.$orders)))
        )
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(.writes(.deleteResponse(id: "B", result: .success(())))) {
            $0.$orders.withLock {
                $0.removeAll {
                    $0.id == "B"
                }
            }
        }

        // Then
        await store.receive(\.writes.delegate.deleted, "B") {
            $0.detail.path.removeLast()
        }
        #expect(store.state.detail.path.count == 1)
        #expect(store.state.detail.path.ids.first == 0)
        #expect(store.state.detail.path.first?.detail?.orderID == "A")
    }

    /// 驗證寫入功能回報合併完成、目前詳情的 A 是合併來源時，容器清空詳情，也不改開合併結果 M
    @Test
    func writes_合併目前詳情來源_清除詳情且不開啟結果() async {
        // Given
        var initial = OrdersFeature.State(orders: [
            LedgerOrder.fixture(id: "M", mergedSourceIDs: ["A"]),
            LedgerOrder.fixture(id: "A", status: .merged),
        ])
        initial.detail.showDetail(orderID: "A")
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(.writes(.delegate(.merged(id: "M")))) {
            $0.detail.path.removeAll()
        }

        // Then
        await store.finish()
        #expect(store.state.detail.path.isEmpty)
    }

    /// 驗證合併來源是 A、B 而目前詳情是不相關的訂單 D 時，容器不動路徑，原元素與識別值照舊
    @Test
    func writes_合併無關訂單_保留目前詳情與路徑識別值() async {
        // Given
        var initial = OrdersFeature.State(orders: [
            LedgerOrder.fixture(id: "M", mergedSourceIDs: ["A", "B"]),
            LedgerOrder.fixture(id: "A", status: .merged),
            LedgerOrder.fixture(id: "B", status: .merged),
            LedgerOrder.fixture(id: "D"),
        ])
        initial.detail.showDetail(orderID: "D")
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(.writes(.delegate(.merged(id: "M"))))

        // Then
        await store.finish()
        #expect(Array(store.state.detail.path.ids) == [0])
        #expect(store.state.detail.path.count == 1)
        #expect(store.state.detail.path.first?.detail?.orderID == "D")
    }

    /// 驗證批次勾選其他訂單後，保留目前詳情路徑及元素識別值
    @Test
    func list_批次勾選其他訂單_保留目前詳情路徑() async {
        // Given
        var initial = OrdersFeature.State(orders: [
            LedgerOrder.fixture(id: "BL-2604-017"),
            LedgerOrder.fixture(id: "BL-2604-012"),
            LedgerOrder.fixture(id: "BL-2604-018"),
        ])
        initial.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        initial.detail.showDetail(orderID: "BL-2604-017")
        initial.list.isSelecting = true
        initial.list.selectedOrderIDs = ["BL-2604-012"]
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(.list(.view(.orderSelectionToggled("BL-2604-018")))) {
            $0.list.selectedOrderIDs = ["BL-2604-012", "BL-2604-018"]
        }

        // Then
        await store.finish()
        #expect(store.state.list.selectedOrderIDs == ["BL-2604-012", "BL-2604-018"])
        #expect(Array(store.state.detail.path.ids) == [0])
        #expect(store.state.detail.path.first?.detail?.orderID == "BL-2604-017")
    }

    /// 驗證全選批次訂單後，保留目前詳情路徑及元素識別值
    @Test
    func list_全選批次訂單_保留目前詳情路徑() async {
        // Given
        var initial = OrdersFeature.State(orders: [
            LedgerOrder.fixture(id: "BL-2604-017"),
            LedgerOrder.fixture(id: "BL-2604-012"),
            LedgerOrder.fixture(id: "BL-2604-018"),
        ])
        initial.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        initial.detail.showDetail(orderID: "BL-2604-017")
        initial.list.isSelecting = true
        initial.list.selectedOrderIDs = ["BL-2604-012"]
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(.list(.view(.selectAllTapped))) {
            $0.list.selectedOrderIDs = ["BL-2604-017", "BL-2604-012", "BL-2604-018"]
        }

        // Then
        await store.finish()
        #expect(store.state.list.selectedOrderIDs == ["BL-2604-017", "BL-2604-012", "BL-2604-018"])
        #expect(Array(store.state.detail.path.ids) == [0])
        #expect(store.state.detail.path.first?.detail?.orderID == "BL-2604-017")
    }

    /// 驗證訂單狀態改成篩選外後，仍保留詳情路徑且清單篩選結果為空
    @Test
    func writes_詳情改成篩選外狀態_保留路徑並更新內容() async {
        // Given
        var initial = OrdersFeature.State(orders: [
            LedgerOrder.fixture(id: "A", status: .confirmed),
        ])
        initial.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        initial.list.selectedStatus = .status(.confirmed)
        initial.detail.showDetail(orderID: "A")
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }
        let changed = LedgerOrder.fixture(id: "A", status: .arrived)

        // When
        await store.send(.writes(.statusResponse(id: "A", result: .success([changed])))) {
            $0.$orders.withLock {
                $0 = [changed]
            }
        }

        // Then
        #expect(Array(store.state.detail.path.ids) == [0])
        #expect(store.state.detail.path.last?.detail?.orderID == "A")
        #expect(store.state.detail.path.last?.detail?.order?.status == .arrived)
        #expect(store.state.list.filteredOrders.isEmpty)
    }

    /// 驗證首次讀到 A、B 兩筆訂單時，只更新共用清單與已載入旗標，詳情維持空白等使用者點選
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func load_首載訂單_不自動開啟詳情() async {
        // Given
        let initial = OrdersFeature.State(orders: [])
        let updatedOrders = [LedgerOrder.fixture(id: "A"), LedgerOrder.fixture(id: "B")]
        let outcome = OrdersLoadFeature.Outcome(orders: .success(updatedOrders), sequence: 0)
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(.load(.loadResponse(outcome))) {
            $0.$orders.withLock {
                $0 = updatedOrders
            }
            $0.load.$hasLoaded.withLock {
                $0 = true
            }
        }
        await store.receive(\.load.delegate.contentApplied)

        // Then
        #expect(store.state.orders.map(\.id) == ["A", "B"])
        #expect(store.state.detail.path.isEmpty)
    }

    /// 驗證重新讀取只對調 A、B 順序、目前詳情的 B 仍在清單時，容器沿用原路徑元素，畫面不重新推入
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func load_刷新仍包含目前詳情_保留路徑識別值與詳情() async {
        // Given
        var initial = OrdersFeature.State(orders: [
            LedgerOrder.fixture(id: "B"),
            LedgerOrder.fixture(id: "A"),
        ])
        initial.detail.showDetail(orderID: "B")
        initial.load.$hasLoaded.withLock {
            $0 = true
        }
        let updatedOrders = [LedgerOrder.fixture(id: "A"), LedgerOrder.fixture(id: "B")]
        let outcome = OrdersLoadFeature.Outcome(orders: .success(updatedOrders), sequence: 0)
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(.load(.loadResponse(outcome))) {
            $0.$orders.withLock {
                $0 = updatedOrders
            }
        }
        await store.receive(\.load.delegate.contentApplied)

        // Then
        #expect(store.state.orders.map(\.id) == ["A", "B"])
        #expect(Array(store.state.detail.path.ids) == [0])
        #expect(store.state.detail.path.last?.detail?.orderID == "B")
    }

    /// 驗證載入移除詳情訂單時清空失效路徑，不會自動選取相鄰訂單
    @Test
    func load_詳情訂單合併後消失_清空失效路徑() async {
        // Given
        let mergedOrder = LedgerOrder.fixture(id: "M", mergedSourceIDs: ["A"])
        var initial = OrdersFeature.State(orders: [
            LedgerOrder.fixture(id: "A"),
            LedgerOrder.fixture(id: "B"),
        ])
        initial.detail.showDetail(orderID: "A")
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        let outcome = OrdersLoadFeature.Outcome(
            orders: .success([mergedOrder, LedgerOrder.fixture(id: "B")]),
            sequence: 0
        )
        await store.send(.load(.loadResponse(outcome))) {
            $0.$orders.withLock {
                $0 = [mergedOrder, LedgerOrder.fixture(id: "B")]
            }
            $0.load.$hasLoaded.withLock {
                $0 = true
            }
        }
        await store.receive(\.load.delegate.contentApplied) {
            $0.detail.path.removeAll()
        }

        // Then
        #expect(store.state.detail.path.isEmpty)
    }

    /// 驗證系統返回清單使選取變成 `nil` 時，容器移除詳情，畫面回到沒有選取任何訂單
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func detailSelectionChanged_原生返回清單_清空路徑() async {
        // Given
        var initial = OrdersFeature.State(orders: [LedgerOrder.fixture(id: "A")])
        initial.detail.showDetail(orderID: "A")
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(.view(.detailSelectionChanged(nil))) {
            $0.detail.path.removeAll()
        }

        // Then
        #expect(store.state.detail.path.isEmpty)
    }

    /// 驗證清單再次選取正在顯示的訂單 A 時，容器不替換路徑元素，詳情畫面不會重新推入
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func detailSelectionChanged_重選目前訂單_保留路徑元素識別值() async {
        // Given
        var initial = OrdersFeature.State(orders: [LedgerOrder.fixture(id: "A")])
        initial.detail.showDetail(orderID: "A")
        let initialPathIDs = Array(initial.detail.path.ids)
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(.view(.detailSelectionChanged("A")))

        // Then
        #expect(Array(store.state.detail.path.ids) == initialPathIDs)
        #expect(Array(store.state.detail.path.ids) == [0])
        #expect(store.state.detail.path.count == 1)
        #expect(store.state.detail.path.first?.detail?.orderID == "A")
    }

    /// 驗證清單送出共用訂單裡不存在的識別值時，容器忽略這次選取，仍顯示原本訂單 A 的詳情
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func detailSelectionChanged_訂單不存在_保留路徑() async {
        // Given
        var initial = OrdersFeature.State(orders: [LedgerOrder.fixture(id: "A")])
        initial.detail.showDetail(orderID: "A")
        let initialPathIDs = Array(initial.detail.path.ids)
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(.view(.detailSelectionChanged("missing")))

        // Then
        #expect(Array(store.state.detail.path.ids) == initialPathIDs)
        #expect(store.state.detail.path.count == 1)
        #expect(store.state.detail.path.last?.detail?.orderID == "A")
    }

    /// 驗證詳情顯示 A 時改選 B，容器先移除 A 再推入 B，路徑只剩一個識別值不同的新元素
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func detailSelectionChanged_選取其他訂單_以新詳情取代路徑() async {
        // Given
        var initial = OrdersFeature.State(orders: [
            LedgerOrder.fixture(id: "A"),
            LedgerOrder.fixture(id: "B"),
        ])
        initial.detail.showDetail(orderID: "A")
        let initialPathIDs = Array(initial.detail.path.ids)
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(.view(.detailSelectionChanged("B"))) {
            $0.detail.path.removeAll()
            $0.detail.path[id: 1] = .detail(
                OrderDetailFeature.State(orderID: "B", orders: SharedReader(initial.$orders))
            )
        }

        // Then
        #expect(Array(store.state.detail.path.ids) == [1])
        #expect(Array(store.state.detail.path.ids) != initialPathIDs)
        #expect(store.state.detail.path.count == 1)
        #expect(store.state.detail.path.first?.detail?.orderID == "B")
    }

    /// 驗證篩選面板套用排除推入詳情的類別後，下一個動作清空詳情路徑
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func list_篩選面板排除推入詳情_清空路徑() async {
        // Given
        var initial = makeInitialState()
        initial.detail.showDetail(orderID: "A")
        initial.list.destination = .filterSheet(
            OrderFilterFeatureTestSupport.makeState(for: initial.list)
        )
        let appliedSelection = OrderFilterSelection(categories: ["books"])
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(
            .list(.destination(.presented(.filterSheet(.delegate(.applied(appliedSelection))))))
        ) {
            $0.list.selectedCategories = ["books"]
            $0.list.destination = nil
        }

        // Then
        await store.receive(\.filterConditionsChanged) {
            $0.detail.path.removeAll()
        }
        #expect(store.state.detail.path.isEmpty)
    }

    /// 驗證類別選擇器套用排除推入詳情的類別後，下一個動作清空詳情路徑
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func list_類別選擇器排除推入詳情_清空路徑() async {
        // Given
        var initial = makeInitialState()
        initial.detail.showDetail(orderID: "A")
        initial.list.destination = .categoryPicker(
            OrderCategoryPickerFeatureTestSupport.makeState(for: initial.list)
        )
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(
            .list(.destination(.presented(.categoryPicker(.delegate(.applied(["books"]))))))
        ) {
            $0.list.selectedCategories = ["books"]
            $0.list.destination = nil
        }

        // Then
        await store.receive(\.filterConditionsChanged) {
            $0.detail.path.removeAll()
        }
        #expect(store.state.detail.path.isEmpty)
    }

    /// 驗證清單狀態篩選排除推入詳情的訂單後，下一個動作清空詳情路徑
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func list_狀態篩選排除推入詳情_清空路徑() async {
        // Given
        var initial = makeInitialState()
        initial.detail.showDetail(orderID: "A")
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(.list(.view(.statusFilterSelected(.status(.arrived))))) {
            $0.list.selectedStatus = .status(.arrived)
        }

        // Then
        await store.receive(\.filterConditionsChanged) {
            $0.detail.path.removeAll()
        }
        #expect(store.state.detail.path.isEmpty)
    }

    /// 驗證狀態篩選切到集運中、詳情顯示的出貨中訂單 A 仍在結果內時，容器不重建詳情子狀態
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func list_狀態篩選仍命中推入詳情_保留路徑識別值與詳情() async {
        // Given
        var initial = makeInitialState()
        initial.detail.showDetail(orderID: "A")
        let retained = initial.detail.path.first?.detail
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(.list(.view(.statusFilterSelected(.shipping)))) {
            $0.list.selectedStatus = .shipping
        }

        // Then
        #expect(Array(store.state.detail.path.ids) == [0])
        #expect(store.state.detail.path.first?.detail == retained)
    }

    /// 驗證日期篩選改為本月、今天成立的訂單 A 仍在結果內時，容器不重建它的詳情子狀態
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func list_日期篩選仍命中推入詳情_保留路徑識別值與詳情() async {
        // Given
        var initial = makeInitialState()
        initial.detail.showDetail(orderID: "A")
        let retained = initial.detail.path.first?.detail
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(.list(.view(.datePeriodSelected(.thisMonth)))) {
            $0.list.selectedDatePeriod = .thisMonth
        }

        // Then
        #expect(Array(store.state.detail.path.ids) == [0])
        #expect(store.state.detail.path.last?.detail == retained)
    }

    /// 驗證付款篩選改為訂單 A 使用的付款方式時，容器沿用推入中的詳情元素與子狀態
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func list_付款篩選仍命中推入詳情_保留路徑識別值與詳情() async {
        // Given
        var initial = makeInitialState()
        initial.detail.showDetail(orderID: "A")
        let retained = initial.detail.path.first?.detail
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(.list(.view(.paymentMethodFilterSelected("付款")))) {
            $0.list.selectedPaymentMethod = "付款"
        }

        // Then
        #expect(Array(store.state.detail.path.ids) == [0])
        #expect(store.state.detail.path.last?.detail == retained)
    }

    /// 驗證類別選擇器套用訂單 A 所屬的 beauty 類別時，容器沿用推入中的詳情元素與子狀態
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func list_類別選擇器仍命中推入詳情_保留路徑識別值與詳情() async {
        // Given
        var initial = makeInitialState()
        initial.detail.showDetail(orderID: "A")
        initial.list.destination = .categoryPicker(
            OrderCategoryPickerFeatureTestSupport.makeState(for: initial.list)
        )
        let retained = initial.detail.path.first?.detail
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(
            .list(.destination(.presented(.categoryPicker(.delegate(.applied(["beauty"]))))))
        ) {
            $0.list.selectedCategories = ["beauty"]
            $0.list.destination = nil
        }

        // Then
        #expect(Array(store.state.detail.path.ids) == [0])
        #expect(store.state.detail.path.last?.detail == retained)
    }

    /// 驗證篩選面板套用訂單 A 所屬的 beauty 類別並關閉時，容器沿用推入中的詳情元素與子狀態
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func list_篩選面板仍命中推入詳情_保留路徑識別值與詳情() async {
        // Given
        var initial = makeInitialState()
        initial.detail.showDetail(orderID: "A")
        initial.list.destination = .filterSheet(
            OrderFilterFeatureTestSupport.makeState(for: initial.list)
        )
        let retained = initial.detail.path.first?.detail
        let appliedSelection = OrderFilterSelection(categories: ["beauty"])
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(
            .list(.destination(.presented(.filterSheet(.delegate(.applied(appliedSelection))))))
        ) {
            $0.list.selectedCategories = ["beauty"]
            $0.list.destination = nil
        }

        // Then
        #expect(Array(store.state.detail.path.ids) == [0])
        #expect(store.state.detail.path.last?.detail == retained)
    }

    /// 驗證搜尋文字「客戶」仍比對到目前詳情的訂單 A 時，容器不重建它的詳情子狀態
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func list_搜尋仍命中推入詳情_保留路徑識別值與詳情() async {
        // Given
        var initial = makeInitialState()
        initial.detail.showDetail(orderID: "A")
        let retained = initial.detail.path.first?.detail
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(.list(.view(.searchTextChanged("客戶")))) {
            $0.list.searchText = "客戶"
        }

        // Then
        #expect(Array(store.state.detail.path.ids) == [0])
        #expect(store.state.detail.path.last?.detail == retained)
    }

    /// 驗證搜尋排除目前詳情時，容器當下保留路徑，下一個動作才清空，避免畫面更新中讀到舊訂單
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func list_搜尋排除推入詳情_下一個動作清空路徑() async {
        // Given
        var initial = makeInitialState()
        initial.detail.showDetail(orderID: "A")
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(.list(.view(.searchTextChanged("不存在")))) {
            $0.list.searchText = "不存在"
        }

        // Then
        #expect(store.state.selectedOrderID == "A")
        #expect(store.state.detail.path.count == 1)
        await store.receive(\.filterConditionsChanged) {
            $0.detail.path.removeAll()
        }
        #expect(store.state.detail.path.isEmpty)
    }

    /// 驗證日期篩選排除目前詳情時，下一個動作清空詳情路徑
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func list_日期篩選排除推入詳情_清空路徑() async {
        // Given
        var initial = makeInitialState()
        initial.detail.showDetail(orderID: "A")
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(.list(.view(.datePeriodSelected(.lastMonth)))) {
            $0.list.selectedDatePeriod = .lastMonth
        }

        // Then
        await store.receive(\.filterConditionsChanged) {
            $0.detail.path.removeAll()
        }
        #expect(store.state.detail.path.isEmpty)
    }

    /// 驗證付款篩選排除目前詳情時，下一個動作清空詳情路徑
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func list_付款篩選排除推入詳情_清空路徑() async {
        // Given
        var initial = makeInitialState()
        initial.detail.showDetail(orderID: "A")
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(.list(.view(.paymentMethodFilterSelected("其他")))) {
            $0.list.selectedPaymentMethod = "其他"
        }

        // Then
        await store.receive(\.filterConditionsChanged) {
            $0.detail.path.removeAll()
        }
        #expect(store.state.detail.path.isEmpty)
    }

    /// 驗證清除類別篩選後訂單 A 仍在結果內時，容器只重設篩選條件，不重建詳情
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func list_清除篩選仍命中推入詳情_保留路徑識別值與詳情() async {
        // Given
        var initial = makeInitialState()
        initial.list.selectedCategories = ["beauty"]
        initial.detail.showDetail(orderID: "A")
        let retained = initial.detail.path.first?.detail
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(.list(.view(.clearFiltersTapped))) {
            $0.list.selectedCategories = []
        }

        // Then
        #expect(Array(store.state.detail.path.ids) == [0])
        #expect(store.state.detail.path.last?.detail == retained)
    }

    /// 驗證沒有開啟詳情時清除類別篩選，只重設篩選條件，容器不替使用者選任何訂單
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func list_清除篩選且無詳情_不自動開啟詳情() async {
        // Given
        var initial = makeInitialState()
        initial.list.selectedCategories = ["beauty"]
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(.list(.view(.clearFiltersTapped))) {
            $0.list.selectedCategories = []
        }

        // Then
        #expect(store.state.detail.path.isEmpty)
    }

    /// 驗證批次多選不會清除明確開啟但被目前篩選排除的詳情
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func list_進入批次模式且詳情不符篩選_保留明確目標() async {
        // Given
        var initial = makeInitialState()
        initial.list.selectedStatus = .status(.arrived)
        initial.detail.showDetail(orderID: "A")
        let retained = initial.detail.path.first?.detail
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        }

        // When
        await store.send(.list(.view(.selectionModeToggled))) {
            $0.list.isSelecting = true
        }

        // Then
        #expect(Array(store.state.detail.path.ids) == [0])
        #expect(store.state.detail.path.first?.detail == retained)
    }
}

// MARK: - Private Method

private extension OrdersFeatureDetailTests {

    /// 建立含兩筆固定訂單與已記錄日期脈絡的詳情測試初始狀態
    ///
    /// - Returns: 可供清單操作與詳情路徑測試使用的訂單狀態
    func makeInitialState() -> OrdersFeature.State {
        var state = OrdersFeature.State(orders: [
            OrdersFeatureTestSupport.makeOrder(id: "A", category: "beauty", status: .shipping),
            OrdersFeatureTestSupport.makeOrder(id: "B", category: "books", status: .arrived),
        ])
        state.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        return state
    }
}
