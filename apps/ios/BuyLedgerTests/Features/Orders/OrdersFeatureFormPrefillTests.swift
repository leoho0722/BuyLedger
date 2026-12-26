//
//  OrdersFeatureFormPrefillTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/9.
//

import Clocks
import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrdersFeature` 的單元測試，涵蓋新增與合併確認表單的預填內容，以及合併候選完成後由容器組出的合併草稿
@Suite(.dependencies(LedgerChangeClient.keepUnchanged))
struct OrdersFeatureFormPrefillTests {

    /// 驗證新增表單帶入傳入的識別值與現在時間，幣別沿用狀態的 `defaultCurrency`，且沒有合併來源
    ///
    /// - Throws: 目的地不是訂單編輯表單時由 `#require` 丟出
    @Test
    func presentNewOrder_新增表單_帶入識別值現在時間與預設幣別() throws {
        // Given
        var state = OrdersFeatureTestSupport.makeState(orders: [])
        state.defaultCurrency = .usd

        // When
        state.presentNewOrder(
            id: UUID(4),
            now: OrdersFeatureTestSupport.now,
            calendar: TestEnvironment.fixedCalendar()
        )

        // Then
        let edit = try #require(state.presentation.destination?.edit)
        #expect(edit.id == UUID(4))
        #expect(edit.original == nil)
        #expect(edit.draft.date == OrdersFeatureTestSupport.now)
        #expect(edit.draft.currency == .usd)
        #expect(edit.draft.status == .quoting)
        #expect(edit.draft.customerName == "")
        #expect(edit.mergeSourceIDs.isEmpty)
        #expect(edit.calendar == TestEnvironment.fixedCalendar())
    }

    /// 驗證同客戶的兩筆訂單完成候選選取後，容器組出的合併草稿取主訂單的身分欄位，金額加總，項目依序併入
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    @MainActor
    func presentation_同客戶訂單_確認草稿取主訂單身分並加總金額() async {
        // Given
        let now = OrdersFeatureTestSupport.now
        let primary = LedgerOrder.fixture(
            id: "P",
            status: .confirmed,
            items: [
                LedgerOrderItem(
                    id: UUID(1),
                    name: "主品項",
                    quantity: 1,
                    unitPrice: 1_000
                ),
            ],
            itemCost: 300,
            chargedAmount: 1_000,
            orderSource: "主來源",
            categories: ["服飾", "鞋"],
            paymentMethod: "現金",
            notes: "主備註",
            campaignNames: ["春團"],
            paymentReceiptStatus: .received,
            photos: [Data([1])]
        )
        let secondary = LedgerOrder.fixture(
            id: "S",
            items: [
                LedgerOrderItem(
                    id: UUID(2),
                    name: "副品項",
                    quantity: 2,
                    unitPrice: 250
                ),
            ],
            itemCost: 200,
            chargedAmount: 500,
            orderSource: "副來源",
            categories: ["鞋", "帽"],
            paymentMethod: "現金",
            notes: "副備註",
            campaignNames: ["春團", "夏團"],
            photos: [Data([2])]
        )
        var expectedDraft = OrderDraft(original: nil, currentDate: now)
        expectedDraft.customerName = "測試客戶"
        expectedDraft.orderSource = "主來源"
        expectedDraft.categories = ["服飾", "鞋", "帽"]
        expectedDraft.status = .confirmed
        expectedDraft.currency = .twd
        expectedDraft.date = now
        expectedDraft.chargedAmount = 1_500
        expectedDraft.itemCost = 500
        expectedDraft.items = [
            LedgerOrderItem(
                id: UUID(1),
                name: "主品項",
                quantity: 1,
                unitPrice: 1_000
            ),
            LedgerOrderItem(
                id: UUID(2),
                name: "副品項",
                quantity: 2,
                unitPrice: 250
            ),
        ]
        expectedDraft.notes = "主備註\n----------\n副備註"
        expectedDraft.paymentMethod = "現金"
        expectedDraft.campaignNames = ["春團", "夏團"]
        expectedDraft.paymentReceiptStatus = .received
        let expectedConfirmation = makeExpectedConfirmation(
            draft: expectedDraft,
            options: OrderEditOptions(calendar: TestEnvironment.fixedCalendar()),
            mergeSources: [primary, secondary]
        )
        let clock = TestClock()
        let store = makeStore(initial: OrdersFeatureTestSupport.makeState(orders: []), clock: clock)

        // When
        await store.send(
            .presentation(
                .delegate(
                    .mergeCandidatesCompleted(
                        primary: primary,
                        secondary: secondary,
                        keptPhotos: []
                    )
                )
            )
        )

        // Then
        await store.receive(\.presentation.mergeCandidateCompleted) {
            $0.presentation.queue.isFormClosing = true
            $0.presentation.queue.isAwaitingMergeConfirmation = true
        }
        await clock.advance(by: .milliseconds(500))
        // 候選 sheet 尚未關好，確認表單先暫存在佇列
        await store.receive(\.presentation.delegate.mergeConfirmationDue) {
            $0.presentation.queue.pendingMergeConfirmation = .edit(expectedConfirmation)
        }
        await store.finish()
    }

    // spectra-scenario: order-merge / Cardless payment method wins on conflict
    /// 驗證主訂單為現金、副訂單為無卡付款時，合併草稿採用副訂單的付款方式與對帳狀態
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    @MainActor
    func presentation_副訂單為無卡付款_確認草稿採用副訂單的付款欄位() async {
        // Given
        let now = OrdersFeatureTestSupport.now
        let state = OrdersFeatureTestSupport.makeState(orders: [])
        let cardlessMethod = PaymentMethodInfo(
            name: "無卡付款",
            isCardless: true,
            isBankTransfer: false
        )
        state.$lookupCatalog = SharedReader(value: LookupCatalog(paymentMethods: [cardlessMethod]))
        state.list.$lookupCatalog = state.$lookupCatalog
        let primary = LedgerOrder.fixture(id: "P", paymentMethod: "現金")
        let secondary = LedgerOrder.fixture(
            id: "S",
            paymentMethod: "無卡付款",
            reconciliationStatus: "已對帳"
        )
        var expectedDraft = OrderDraft(original: nil, currentDate: now)
        expectedDraft.customerName = "測試客戶"
        expectedDraft.orderSource = "測試來源"
        expectedDraft.status = .confirmed
        expectedDraft.paymentMethod = "無卡付款"
        expectedDraft.reconciliationStatus = "已對帳"
        let expectedConfirmation = makeExpectedConfirmation(
            draft: expectedDraft,
            options: OrderEditOptions(
                paymentMethods: [cardlessMethod],
                calendar: TestEnvironment.fixedCalendar()
            ),
            mergeSources: [primary, secondary]
        )
        let clock = TestClock()
        let store = makeStore(initial: state, clock: clock)

        // When
        await store.send(
            .presentation(
                .delegate(
                    .mergeCandidatesCompleted(
                        primary: primary,
                        secondary: secondary,
                        keptPhotos: []
                    )
                )
            )
        )

        // Then
        await store.receive(\.presentation.mergeCandidateCompleted) {
            $0.presentation.queue.isFormClosing = true
            $0.presentation.queue.isAwaitingMergeConfirmation = true
        }
        await clock.advance(by: .milliseconds(500))
        await store.receive(\.presentation.delegate.mergeConfirmationDue) {
            $0.presentation.queue.pendingMergeConfirmation = .edit(expectedConfirmation)
        }
        await store.finish()
    }
}

// MARK: - Private Method

private extension OrdersFeatureFormPrefillTests {

    /// 以預期的草稿與選項建立沒有保留照片的合併確認表單狀態
    ///
    /// - Parameters:
    ///   - draft: 預期的合併草稿，以字面值逐欄位設定
    ///   - options: 預期的表單選項
    ///   - mergeSources: 預期的合併來源訂單，主訂單在前
    /// - Returns: 預期的合併確認表單狀態
    func makeExpectedConfirmation(
        draft: OrderDraft,
        options: OrderEditOptions,
        mergeSources: [LedgerOrder]
    ) -> OrderEditFeature.State {
        OrderEditFeature.State(
            id: UUID(0),
            options: options,
            currentDate: OrdersFeatureTestSupport.now,
            prefill: OrderEditFeature.State.Prefill(
                draft: draft,
                mergeSources: mergeSources,
                keptPhotos: []
            )
        )
    }

    /// 建立注入固定識別值、時間與時脈的訂單分頁 `TestStore`
    ///
    /// - Parameters:
    ///   - initial: 訂單分頁初始狀態
    ///   - clock: 控制合併轉場 500ms 延遲的時脈
    /// - Returns: 合併草稿測試使用的 store
    @MainActor
    func makeStore(
        initial: OrdersFeature.State,
        clock: TestClock<Duration>
    ) -> TestStoreOf<OrdersFeature> {
        TestStore(initialState: initial) {
            OrdersFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.uuid = .constant(UUID(0))
            $0.date = .constant(OrdersFeatureTestSupport.now)
        }
    }
}
