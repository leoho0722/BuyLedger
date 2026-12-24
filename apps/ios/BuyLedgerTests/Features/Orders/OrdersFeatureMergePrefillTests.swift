//
//  OrdersFeatureMergePrefillTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/7.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrdersFeature` 的單元測試，以 TestStore 逐步驗證合併草稿的預填欄位與未儲存變更判斷
@MainActor
@Suite(
    .dependencies(TestEnvironment.fixDateEnvironment),
    .dependencies(LedgerChangeClient.keepUnchanged)
)
struct OrdersFeatureMergePrefillTests {

    /// 驗證合併確認表單帶著預填內容與照片開啟，未改動時按取消會直接關閉
    @Test
    func presentation_合併預填草稿未修改_取消直接關閉() async {
        // Given
        let fixture = makeMergePrefillFixture()
        var initial = fixture.initial
        initial.presentation.destination = .edit(fixture.expected)
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        } withDependencies: {
            $0.uuid = .constant(UUID(0))
        }

        // When
        await store.send(.presentation(.destination(.presented(.edit(.view(.cancelTapped))))))

        // Then
        await store.receive(\.presentation.destination.dismiss) {
            $0.presentation.destination = nil
            $0.presentation.queue.isFormClosing = true
        }
        await store.finish()
        #expect(store.state.presentation.destination?.edit == nil)
        #expect(store.state.orders == fixture.orders)
    }

    /// 驗證合併確認表單輸入客戶名稱時，畫面送出整份草稿的 binding action，才判定為已修改，保留的照片不計為變更
    ///
    /// - Note: 畫面綁定 `$store.draft.customerName`，巢狀欄位送出的是整個 `draft`；
    ///   未修改時的對照見 `presentation_合併預填草稿未修改_取消直接關閉`
    @Test
    func presentation_合併確認修改顧客名稱_才判定已修改() async {
        // Given
        let fixture = makeMergePrefillFixture()
        var initial = fixture.initial
        initial.presentation.destination = .edit(fixture.expected)
        var editedDraft = fixture.expected.draft
        editedDraft.customerName = "更名客戶"
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        } withDependencies: {
            $0.uuid = .constant(UUID(0))
        }

        // When
        await store.send(\.presentation.destination.presented.edit.binding.draft, editedDraft) {
            $0.presentation.destination?.modify(\.edit) {
                $0.draft.customerName = "更名客戶"
            }
        }

        // Then
        #expect(store.state.presentation.destination?.edit?.isDirty == true)
        #expect(store.state.presentation.destination?.edit?.draft.customerName == "更名客戶")
        #expect(store.state.presentation.destination?.edit?.initialDraft.customerName == "測試客戶")
        #expect(store.state.presentation.destination?.edit?.photos.draftPhotos == [Data([2])])
        #expect(store.state.presentation.destination?.edit?.photos.hasEditedPhotos == false)
    }

    // spectra-scenario: order-merge / Fee entries merge by name
    /// 驗證合併確認表單帶入合併後的費用清單，主訂單的訂單來源不接受合併後的付款方式時仍保留付款方式，開啟時不判定為已修改
    ///
    /// - Throws: 找不到合併確認表單的編輯狀態時由 `#require` 丟出
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func presentation_合併確認開啟_帶入合併後的費用清單並保留付款方式() async throws {
        // Given
        let fixture = makeMergeFeeFixture()
        let store = TestStore(initialState: fixture.initial) {
            OrdersFeature()
        } withDependencies: {
            $0.uuid = .constant(UUID(0))
        }

        // When
        await store.send(
            .presentation(
                .delegate(
                    .mergeConfirmationDue(
                        merged: fixture.merged,
                        sources: fixture.sources,
                        keptPhotos: []
                    )
                )
            )
        ) {
            $0.presentation.destination = .edit(fixture.expected)
        }

        // Then
        let edit = try #require(store.state.presentation.destination?.edit)
        #expect(edit.draft.feeEntries == fixture.mergedEntries)
        #expect(edit.draft.paymentMethod == "信用卡")
        #expect(edit.isDirty == false)
    }

    /// 驗證合併確認表單內修改預填的費用數值後，費用清單更新為新數值，並判定為已修改
    @Test(.dependencies(TestEnvironment.fixDateEnvironment))
    func presentation_合併確認修改預填的費用數值_更新費用並判定已修改() async {
        // Given
        let fixture = makeMergeFeeFixture()
        var initial = fixture.initial
        initial.presentation.destination = .edit(fixture.expected)
        let editedEntry = OrderFeeEntry.fixture(
            name: "平台手續費",
            value: Decimal.literal("0.05"),
            origin: .orderSource
        )
        let store = TestStore(initialState: initial) {
            OrdersFeature()
        } withDependencies: {
            $0.uuid = .constant(UUID(0))
        }

        // When
        await store.send(
            .presentation(
                .destination(.presented(.edit(.view(.feeValueChanged(name: "平台手續費", value: 5)))))
            )
        ) {
            $0.presentation.destination?.modify(\.edit) {
                $0.draft.feeEntries = [editedEntry, fixture.mergedEntries[1]]
            }
        }

        // Then
        #expect(store.state.presentation.destination?.edit?.isDirty == true)
    }
}

// MARK: - Nested Types

private extension OrdersFeatureMergePrefillTests {

    /// 合併確認帶入費用清單測試的起始狀態、合併結果與預期表單
    struct MergeFeeFixture {

        /// 主檔有訂單來源蝦皮 (沒有接受任何付款方式) 與信用卡的訂單分頁初始狀態
        let initial: OrdersFeature.State

        /// 合併後訂單帶著的費用清單，平台手續費在前、包材費在後
        let mergedEntries: [OrderFeeEntry]

        /// 合併結果訂單，付款方式為蝦皮不接受的信用卡
        let merged: LedgerOrder

        /// 計算合併結果時的來源訂單，主訂單在前
        let sources: [LedgerOrder]

        /// 帶著合併費用清單與保留付款方式的預期表單狀態
        let expected: OrderEditFeature.State
    }

    /// 合併預填測試的起始狀態、初始訂單與預期表單
    struct MergePrefillFixture {

        /// 放入兩筆待合併訂單的訂單分頁初始狀態
        let initial: OrdersFeature.State

        /// 初始狀態放入的兩筆訂單 (斷言訂單未被改動時比對)
        let orders: [LedgerOrder]

        /// 金額為字面值 1,500、帶著預填內容與保留照片的預期表單狀態
        let expected: OrderEditFeature.State
    }
}

// MARK: - Private Method

private extension OrdersFeatureMergePrefillTests {

    /// 建立主檔有蝦皮與信用卡、蝦皮不接受信用卡的訂單分頁，以及帶著兩筆費用的合併結果與字面值預期表單
    ///
    /// - Returns: 訂單分頁初始狀態、合併費用清單、合併結果與預期表單狀態
    func makeMergeFeeFixture() -> MergeFeeFixture {
        let paymentMethod = PaymentMethodInfo(name: "信用卡", isCardless: false, isBankTransfer: false)
        let orderSourceInfo = OrderSourceInfo.fixture(name: "蝦皮")
        let feeItem = FeeItemInfo.fixture(name: "平台手續費")
        let initial = OrdersFeatureTestSupport.makeState(orders: [])
        initial.$lookupCatalog = SharedReader(
            value: LookupCatalog(
                orderSourceInfos: [orderSourceInfo],
                paymentMethods: [paymentMethod],
                feeItems: [feeItem]
            )
        )
        initial.list.$lookupCatalog = initial.$lookupCatalog
        let mergedEntries = [
            OrderFeeEntry.fixture(
                name: "平台手續費",
                value: Decimal.literal("0.0467"),
                origin: .orderSource
            ),
            OrderFeeEntry.fixture(name: "包材費", calculation: .fixedAmount, value: 60),
        ]
        let merged = LedgerOrder.fixture(
            id: "MERGED",
            date: TestEnvironment.fixedNow,
            orderSource: "蝦皮",
            paymentMethod: "信用卡",
            mergedSourceIDs: ["PRIMARY", "SECONDARY"],
            feeEntries: mergedEntries
        )
        let sources = [
            LedgerOrder.fixture(id: "PRIMARY", date: TestEnvironment.fixedNow, orderSource: "蝦皮"),
            LedgerOrder.fixture(id: "SECONDARY", date: TestEnvironment.fixedNow),
        ]
        var expectedDraft = OrderDraft(original: nil, currentDate: TestEnvironment.fixedNow)
        expectedDraft.customerName = "測試客戶"
        expectedDraft.orderSource = "蝦皮"
        expectedDraft.status = .confirmed
        expectedDraft.paymentMethod = "信用卡"
        expectedDraft.feeEntries = mergedEntries
        let expected = OrderEditFeature.State(
            id: UUID(0),
            options: OrderEditOptions(
                paymentMethods: [paymentMethod],
                feeItems: [feeItem],
                orderSourceInfos: [orderSourceInfo],
                calendar: TestEnvironment.fixedCalendar()
            ),
            currentDate: TestEnvironment.fixedNow,
            prefill: OrderEditFeature.State.Prefill(
                draft: expectedDraft,
                mergeSources: sources,
                keptPhotos: []
            )
        )
        return MergeFeeFixture(
            initial: initial,
            mergedEntries: mergedEntries,
            merged: merged,
            sources: sources,
            expected: expected
        )
    }

    /// 建立兩筆韓圓訂單與金額為字面值的預期表單，預期表單不由合併結果算出
    ///
    /// - Returns: 訂單分頁初始狀態、初始訂單與預期的表單狀態
    func makeMergePrefillFixture() -> MergePrefillFixture {
        let primary = LedgerOrder.fixture(
            id: "PRIMARY",
            currency: .krw,
            date: TestEnvironment.fixedNow,
            chargedAmount: 1_200,
            orderSource: "",
            paymentMethod: "",
            photos: [Data([1])]
        )
        let secondary = LedgerOrder.fixture(
            id: "SECONDARY",
            currency: .krw,
            date: TestEnvironment.fixedNow,
            chargedAmount: 300,
            orderSource: "",
            paymentMethod: "",
            photos: [Data([2])]
        )
        let initial = withDependencies {
            $0.defaultInMemoryStorage = InMemoryStorage()
        } operation: {
            OrdersFeature.State()
        }
        let orders = [primary, secondary]
        initial.$orders.withLock {
            $0 = orders
        }
        var expectedDraft = OrderDraft(original: nil, currentDate: TestEnvironment.fixedNow)
        expectedDraft.customerName = "測試客戶"
        expectedDraft.orderSource = ""
        expectedDraft.categories = []
        expectedDraft.status = .confirmed
        expectedDraft.currency = .krw
        expectedDraft.chargedAmount = 1_500
        expectedDraft.cardlessDeductionAmount = 0
        expectedDraft.cardlessSupplementAmount = 0
        expectedDraft.itemCost = 0
        expectedDraft.domesticShipping = 0
        expectedDraft.internationalShipping = 0
        expectedDraft.foreignDomesticShipping = 0
        expectedDraft.feeEntries = []
        expectedDraft.items = []
        expectedDraft.notes = ""
        expectedDraft.date = TestEnvironment.fixedNow
        expectedDraft.paymentMethod = ""
        expectedDraft.reconciliationStatus = ""
        expectedDraft.campaignNames = []
        expectedDraft.paymentReceiptStatus = .pending
        let expected = OrderEditFeature.State(
            id: UUID(0),
            options: OrderEditOptions(calendar: TestEnvironment.fixedCalendar()),
            currentDate: TestEnvironment.fixedNow,
            prefill: OrderEditFeature.State.Prefill(
                draft: expectedDraft,
                mergeSources: orders,
                keptPhotos: [Data([2])]
            )
        )
        return MergePrefillFixture(initial: initial, orders: orders, expected: expected)
    }
}
