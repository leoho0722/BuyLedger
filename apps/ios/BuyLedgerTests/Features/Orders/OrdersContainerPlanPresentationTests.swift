//
//  OrdersContainerPlanPresentationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/9.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrdersContainerPlan` 的單元測試，涵蓋新增與合併確認表單的預填內容
struct OrdersContainerPlanPresentationTests {

    /// 驗證新增表單帶入傳入的識別值與現在時間，幣別沿用狀態的 `defaultCurrency`，且沒有合併來源
    ///
    /// - Throws: 目的地不是訂單編輯表單時由 `#require` 丟出
    @Test
    func newOrder_新增表單_帶入識別值現在時間與預設幣別() throws {
        // Given
        var state = OrdersContainerPlanTestSupport.makeState(orders: [])
        state.defaultCurrency = .usd

        // When
        let destination = OrdersContainerPlan.newOrder(
            id: UUID(4),
            state: state,
            now: OrdersContainerPlanTestSupport.now,
            calendar: OrdersContainerPlanTestSupport.calendar
        )

        // Then
        let edit = try #require(OrdersContainerPlanTestSupport.editState(of: destination))
        #expect(edit.id == UUID(4))
        #expect(edit.original == nil)
        #expect(edit.draft.date == OrdersContainerPlanTestSupport.now)
        #expect(edit.draft.currency == .usd)
        #expect(edit.draft.status == .quoting)
        #expect(edit.draft.customerName == "")
        #expect(edit.mergeSourceIDs.isEmpty)
        #expect(edit.calendar == OrdersContainerPlanTestSupport.calendar)
    }

    /// 驗證同客戶的兩筆訂單合併成一筆訂單時，身分欄位取主訂單，金額加總，項目與照片依序併入
    @Test
    func mergedOrder_同客戶訂單_合併後訂單取主訂單身分並加總金額() {
        // Given
        let state = OrdersContainerPlanTestSupport.makeState(orders: [])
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

        // When
        let merged = OrdersContainerPlan.mergedOrder(
            primary: primary,
            secondary: secondary,
            state: state,
            now: OrdersContainerPlanTestSupport.now
        )

        // Then
        #expect(merged.customer.name == "測試客戶")
        #expect(merged.orderSource == "主來源")
        #expect(merged.status == .confirmed)
        #expect(merged.currency == .twd)
        #expect(merged.date == OrdersContainerPlanTestSupport.now)
        #expect(merged.categories == ["服飾", "鞋", "帽"])
        #expect(merged.campaignNames == ["春團", "夏團"])
        #expect(merged.paymentMethod == "現金")
        #expect(merged.paymentReceiptStatus == .received)
        #expect(merged.chargedAmount == 1_500)
        #expect(merged.itemCost == 500)
        #expect(merged.items.map(\.id) == [UUID(1), UUID(2)])
        #expect(merged.notes == "主備註\n----------\n副備註")
        #expect(merged.photos == [Data([1]), Data([2])])
        #expect(merged.mergedSourceIDs == ["P", "S"])
    }

    // spectra-scenario: order-merge / Cardless payment method wins on conflict
    /// 驗證主訂單為現金、副訂單為無卡付款時，合併後的訂單採用副訂單的付款方式與對帳狀態
    @Test
    func mergedOrder_副訂單為無卡付款_採用副訂單的付款欄位() {
        // Given
        let state = OrdersContainerPlanTestSupport.makeState(orders: [])
        state.$lookupCatalog = SharedReader(
            value: LookupCatalog(paymentMethods: [
                PaymentMethodInfo(
                    name: "無卡付款",
                    isCardless: true,
                    isBankTransfer: false,
                    isCashOnDelivery: false
                ),
            ])
        )
        state.list.$lookupCatalog = state.$lookupCatalog
        let primary = LedgerOrder.fixture(id: "P", paymentMethod: "現金")
        let secondary = LedgerOrder.fixture(
            id: "S",
            paymentMethod: "無卡付款",
            reconciliationStatus: "已對帳",
            isCashOnDelivery: true
        )

        // When
        let merged = OrdersContainerPlan.mergedOrder(
            primary: primary,
            secondary: secondary,
            state: state,
            now: OrdersContainerPlanTestSupport.now
        )

        // Then
        #expect(merged.paymentMethod == "無卡付款")
        #expect(merged.reconciliationStatus == "已對帳")
    }

    /// 驗證合併確認表單帶著來源編號、草稿欄位與保留的照片開啟，且開啟時沒有未儲存的變更
    ///
    /// - Throws: 目的地不是訂單編輯表單時由 `#require` 丟出
    @Test
    func mergeConfirmation_合併草稿_預填表單含來源編號與保留照片() throws {
        // Given
        let state = OrdersContainerPlanTestSupport.makeState(orders: [])
        let merged = Self.makeMergedOrderFixture()
        let context = OrderDateContext(
            now: OrdersContainerPlanTestSupport.now,
            calendar: OrdersContainerPlanTestSupport.calendar
        )

        // When
        let destination = OrdersContainerPlan.mergeConfirmation(
            merged: merged,
            keptPhotos: [Data([9])],
            state: state,
            formID: UUID(6),
            context: context
        )

        // Then
        let edit = try #require(OrdersContainerPlanTestSupport.editState(of: destination))
        #expect(edit.id == UUID(6))
        #expect(edit.original == nil)
        #expect(edit.mergeSourceIDs == ["P", "S"])
        #expect(edit.isMergeContext)
        #expect(edit.draft.customerName == "測試客戶")
        #expect(edit.draft.orderSource == "合併來源")
        #expect(edit.draft.categories == ["服飾", "鞋"])
        #expect(edit.draft.chargedAmount == 1_500)
        #expect(edit.draft.date == OrdersContainerPlanTestSupport.now)
        #expect(edit.draft.currency == .twd)
        #expect(edit.draft.paymentReceiptStatus == .pending)
        #expect(edit.draft.items.map(\.id) == [UUID(7)])
        #expect(edit.photos.draftPhotos == [Data([9])])
        #expect(!edit.isDirty)
        #expect(edit.calendar == OrdersContainerPlanTestSupport.calendar)
    }
}

// MARK: - Private Method

private extension OrdersContainerPlanPresentationTests {

    /// 以字面值建立合併後的訂單，不經合併規則計算
    ///
    /// - Returns: 客戶為測試客戶、金額為 1,500 且含兩個來源編號的合併後訂單
    static func makeMergedOrderFixture() -> LedgerOrder {
        LedgerOrder.fixture(
            customer: LedgerCustomer(name: "測試客戶", initials: "TC", tier: .regular),
            status: .confirmed,
            currency: .twd,
            date: OrdersContainerPlanTestSupport.now,
            items: [
                LedgerOrderItem(
                    id: UUID(7),
                    name: "合併品項",
                    quantity: 2,
                    unitPrice: 250
                ),
            ],
            itemCost: 500,
            domesticShipping: 50,
            internationalShipping: 0,
            foreignDomesticShipping: 0,
            cardFeeRate: 0.02,
            platformFeeRate: 0,
            paymentFeeRate: 0,
            chargedAmount: 1_500,
            cardlessDeductionAmount: 0,
            cardlessSupplementAmount: 0,
            orderSource: "合併來源",
            categories: ["服飾", "鞋"],
            paymentMethod: "現金",
            notes: "合併備註",
            reconciliationStatus: "",
            campaignNames: ["春團"],
            paymentReceiptStatus: .pending,
            photos: [Data([1])],
            mergedSourceIDs: ["P", "S"]
        )
    }
}
