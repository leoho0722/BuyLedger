//
//  OrdersFeatureListEntryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/9.
//

import ComposableArchitecture
import SwiftUI
import Testing

@testable import BuyLedger

/// `OrdersFeature` 的單元測試，以 TestStore 逐步驗證訂單清單的新增、編輯與詳情入口
@MainActor
@Suite(.dependencies(LedgerChangeClient.keepUnchanged))
struct OrdersFeatureListEntryTests {

    /// 驗證點選既有訂單時，開啟編輯表單，草稿帶入該訂單內容，選項只來自清單中的訂單
    ///
    /// - Note: 預期選項只來自訂單，主檔目錄需為空，因此在 `LookupCatalog.withIsolatedStorage` 內執行
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func list_點選既有訂單_呈現編輯狀態() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            var state = OrdersFeature.State()
            state.refreshDateContext(
                now: TestEnvironment.fixedNow,
                calendar: TestEnvironment.fixedCalendar()
            )
            let original = LedgerOrder.fixture(
                id: "order-1",
                orderSource: "蝦皮",
                categories: ["美妝"],
                paymentMethod: "信用卡"
            )
            state.$orders.withLock {
                $0 = [original]
            }

            let store = TestStore(initialState: state) {
                OrdersFeature()
            } withDependencies: {
                $0.uuid = .incrementing
            }

            let expectedEditState = OrderEditFeature.State(
                original: original,
                id: UUID(0),
                options: OrderEditOptions(
                    orderSources: ["蝦皮"],
                    categories: ["美妝"],
                    paymentMethods: [
                        PaymentMethodInfo(name: "信用卡", isCardless: false, isBankTransfer: false),
                    ],
                    calendar: TestEnvironment.fixedCalendar()
                ),
                currentDate: TestEnvironment.fixedNow
            )

            // When
            await store.send(.list(.delegate(.requested(.edit("order-1"))))) {
                $0.presentation.destination = .edit(expectedEditState)
            }

            // Then
            let edit = store.state.presentation.destination?.edit
            #expect(edit?.original?.id == "order-1")
            #expect(edit?.draft.customerName == "測試客戶")
            #expect(edit?.draft.orderSource == "蝦皮")
            #expect(edit?.draft.categories == ["美妝"])
            #expect(edit?.draft.paymentMethod == "信用卡")
        }
    }

    /// 驗證清單要求新增訂單時，容器開啟沒有原訂單的編輯表單，客戶名稱與商品類別都空白
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func list_點選新增訂單_呈現空白編輯狀態() async {
        // Given
        let initial = withDependencies {
            $0.defaultInMemoryStorage = InMemoryStorage()
        } operation: {
            OrdersFeature.State()
        }
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        } withDependencies: {
            $0.uuid = .incrementing
        }

        let expectedEditState = OrderEditFeature.State(
            id: UUID(0),
            options: OrderEditOptions(calendar: TestEnvironment.fixedCalendar()),
            currentDate: TestEnvironment.fixedNow
        )

        // When
        await store.send(.list(.delegate(.requested(.create)))) {
            $0.presentation.destination = .edit(expectedEditState)
        }

        // Then
        #expect(store.state.presentation.destination?.edit?.original == nil)
        #expect(store.state.presentation.destination?.edit?.draft.customerName.isEmpty == true)
        #expect(store.state.presentation.destination?.edit?.draft.categories.isEmpty == true)
    }

    /// 驗證主檔有費用項目與訂單來源設定時，清單要求新增訂單開啟的表單帶入這些選項與套用於新訂單的費用
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func list_點選新增訂單且主檔有費用項目_帶入費用選項與新訂單費用() async {
        // Given
        let feeItems = [
            FeeItemInfo.fixture(
                name: "刷卡手續費",
                defaultValue: Decimal.literal("0.015"),
                appliesToNewOrders: true
            ),
            FeeItemInfo.fixture(name: "包材費", calculation: .fixedAmount, defaultValue: 30),
        ]
        let orderSourceInfos = [
            OrderSourceInfo.fixture(
                name: "蝦皮",
                fees: [FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.05"))]
            ),
        ]
        let initial = OrdersFeatureTestSupport.makeState(orders: [])
        initial.$lookupCatalog = SharedReader(
            value: LookupCatalog(orderSourceInfos: orderSourceInfos, feeItems: feeItems)
        )
        initial.list.$lookupCatalog = initial.$lookupCatalog
        let expectedEntry = OrderFeeEntry.fixture(name: "刷卡手續費", value: Decimal.literal("0.015"))
        let expectedEditState = OrderEditFeature.State(
            id: UUID(0),
            options: OrderEditOptions(
                orderSources: ["蝦皮"],
                feeItems: feeItems,
                orderSourceInfos: orderSourceInfos,
                calendar: TestEnvironment.fixedCalendar()
            ),
            currentDate: TestEnvironment.fixedNow
        )
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        } withDependencies: {
            $0.uuid = .incrementing
        }

        // When
        await store.send(.list(.delegate(.requested(.create)))) {
            $0.presentation.destination = .edit(expectedEditState)
        }

        // Then
        #expect(store.state.presentation.destination?.edit?.draft.feeEntries == [expectedEntry])
        #expect(store.state.presentation.destination?.edit?.pickers.options.feeItems == feeItems)
    }

    /// 驗證主檔有費用項目與訂單來源設定時，點選既有訂單開啟的表單帶入這些選項，草稿沿用訂單的費用，不加入套用於新訂單的項目
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func list_點選既有訂單且主檔有費用項目_帶入費用選項並沿用訂單費用() async {
        // Given
        let feeItems = [
            FeeItemInfo.fixture(name: "刷卡手續費", appliesToNewOrders: true),
            FeeItemInfo.fixture(name: "平台手續費"),
        ]
        let orderSourceInfos = [OrderSourceInfo.fixture(name: "蝦皮")]
        let platform = OrderFeeEntry.fixture(
            name: "平台手續費",
            value: Decimal.literal("0.05"),
            origin: .orderSource
        )
        let original = LedgerOrder.fixture(
            id: "order-1",
            orderSource: "蝦皮",
            categories: ["美妝"],
            paymentMethod: "信用卡",
            feeEntries: [platform]
        )
        var initial = OrdersFeatureTestSupport.makeState(orders: [original])
        initial.$lookupCatalog = SharedReader(
            value: LookupCatalog(orderSourceInfos: orderSourceInfos, feeItems: feeItems)
        )
        initial.list.$lookupCatalog = initial.$lookupCatalog
        initial.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        let expectedEditState = OrderEditFeature.State(
            original: original,
            id: UUID(0),
            options: OrderEditOptions(
                orderSources: ["蝦皮"],
                categories: ["美妝"],
                paymentMethods: [
                    PaymentMethodInfo(name: "信用卡", isCardless: false, isBankTransfer: false),
                ],
                feeItems: feeItems,
                orderSourceInfos: orderSourceInfos,
                calendar: TestEnvironment.fixedCalendar()
            ),
            currentDate: TestEnvironment.fixedNow
        )
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        } withDependencies: {
            $0.uuid = .incrementing
        }

        // When
        await store.send(.list(.delegate(.requested(.edit("order-1"))))) {
            $0.presentation.destination = .edit(expectedEditState)
        }

        // Then
        #expect(store.state.presentation.destination?.edit?.draft.feeEntries == [platform])
        #expect(store.state.presentation.destination?.edit?.pickers.options.feeItems == feeItems)
    }

    /// 驗證編輯既有訂單並儲存後，目前詳情仍維持在 order-2
    @Test
    func presentation_編輯既有訂單_保留目前詳情路徑() async {
        // Given
        let original = LedgerOrder.fixture(id: "order-1", categories: ["美妝"])
        let otherOrder = LedgerOrder.fixture(id: "order-2")

        var draft = OrderEditFeature.State(
            original: original,
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )
        draft.draft.customerName = "改過的客戶"

        var state = OrdersFeature.State(orders: [original, otherOrder])
        state.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        state.presentation.destination = .edit(draft)
        state.detail.showDetail(orderID: "order-2")
        let pathIDsBefore = Array(state.detail.path.ids)

        let savedOrders = LockIsolated<[LedgerOrder]>([])
        let savedBases = LockIsolated<[LedgerOrder]>([])
        let store = TestStore(initialState: state) {
            OrdersFeature()
        } withDependencies: {
            $0.orderService.saveOrder = { order, base in
                savedOrders.withValue {
                    $0.append(order)
                }
                savedBases.withValue {
                    $0.append(base)
                }
            }
        }
        let expectedOrder = LedgerOrder.fixture(
            id: "order-1",
            customer: LedgerCustomer(name: "改過的客戶", initials: "TC", tier: .regular),
            categories: ["美妝"]
        )

        // When
        await store.send(.presentation(.destination(.presented(.edit(.view(.saveTapped))))))

        // Then
        await store.receive(\.presentation.destination.presented.edit.delegate.saveRequested) {
            $0.$orders.withLock {
                $0 = [expectedOrder, otherOrder]
            }
        }
        await store.receive(\.presentation.delegate.saveRequested)
        await store.receive(\.writes.saveRequested) {
            $0.writes.pendingWriteCounts = [original.id: 1]
        }
        await store.receive(\.presentation.destination.dismiss) {
            $0.presentation.destination = nil
            $0.presentation.queue.isFormClosing = true
        }
        await store.receive(\.writes.saveResponse) {
            $0.writes.pendingWriteCounts = [:]
        }
        await store.receive(\.writes.delegate.saved)
        #expect(Array(store.state.detail.path.ids) == pathIDsBefore)
        #expect(store.state.detail.path.last?.detail?.orderID == "order-2")
        #expect(savedOrders.value == [expectedOrder])
        #expect(savedBases.value == [original])
    }

    /// 驗證推入訂單詳情後，堆疊增加一個指向該訂單的詳情元素
    @Test
    func detail_推入訂單明細路徑_增加堆疊元素() async {
        // Given
        let orderID = "BL-2604-018"
        var state = OrdersFeature.State()
        state.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )

        let store = TestStore(initialState: state) {
            OrdersFeature()
        }

        // When
        await store.send(
            .detail(
                .path(
                    .push(
                        id: 0,
                        state: .detail(
                            OrderDetailFeature.State(
                                orderID: orderID,
                                orders: SharedReader(state.$orders)
                            )
                        )
                    )
                )
            )
        ) {
            $0.detail.path[id: 0] = .detail(
                OrderDetailFeature.State(orderID: orderID, orders: SharedReader(state.$orders))
            )
        }

        // Then
        #expect(store.state.detail.path.count == 1)
        #expect(store.state.detail.path[id: 0]?.detail?.orderID == orderID)
    }
}
