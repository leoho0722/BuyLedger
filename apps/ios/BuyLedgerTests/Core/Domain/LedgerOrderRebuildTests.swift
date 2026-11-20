//
//  LedgerOrderRebuildTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/17.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `LedgerOrder` 重建函式的單元測試，來源與預期都由 `makeOrder` 以字面值建出
struct LedgerOrderRebuildTests {

    /// 驗證改名付款方式時，只替換付款方式，其餘欄位與來源訂單相同
    @Test
    func renamingPaymentMethod_改名_只替換付款方式其餘不變() {
        // Given
        let order = makeOrder()
        let newName = "新付款方式"
        let expected = makeOrder(paymentMethod: newName)

        // When
        let result = order.renamingPaymentMethod(to: newName)

        // Then
        #expect(result == expected)
    }

    /// 驗證改名訂單來源時，只替換訂單來源，其餘欄位與來源訂單相同
    @Test
    func renamingOrderSource_改名_只替換訂單來源其餘不變() {
        // Given
        let order = makeOrder()
        let newName = "新來源"
        let expected = makeOrder(orderSource: newName)

        // When
        let result = order.renamingOrderSource(to: newName)

        // Then
        #expect(result == expected)
    }

    /// 驗證改名指定類別時，只替換該類別，其餘類別與其他欄位都與來源訂單相同
    @Test
    func renamingCategory_改名指定類別_只替換該類別其餘不變() {
        // Given
        let order = makeOrder()
        let expected = makeOrder(categories: ["新類別A", "類別B"])

        // When
        let result = order.renamingCategory(from: "類別A", to: "新類別A")

        // Then
        #expect(result == expected)
    }

    /// 驗證改名對帳狀態時，只替換對帳狀態，其餘欄位與來源訂單相同
    @Test
    func renamingReconciliationStatus_改名_只替換對帳狀態其餘不變() {
        // Given
        let order = makeOrder()
        let newName = "新對帳狀態"
        let expected = makeOrder(reconciliationStatus: newName)

        // When
        let result = order.renamingReconciliationStatus(to: newName)

        // Then
        #expect(result == expected)
    }

    /// 驗證改名指定開團時，只替換該開團名稱，其餘開團與其他欄位都與來源訂單相同
    @Test
    func renamingCampaign_改名指定開團_只替換該開團其餘不變() {
        // Given
        let order = makeOrder()
        let expected = makeOrder(campaignNames: ["新開團A", "開團B"])

        // When
        let result = order.renamingCampaign(from: "開團A", to: "新開團A")

        // Then
        #expect(result == expected)
    }

    /// 驗證移除開團時，只剔除該開團名稱，其餘開團與其他欄位都與來源訂單相同
    @Test
    func removingCampaign_移除開團_只剔除該開團其餘不變() {
        // Given
        let order = makeOrder()
        let expected = makeOrder(campaignNames: ["開團A"])

        // When
        let result = order.removingCampaign("開團B")

        // Then
        #expect(result == expected)
    }

    /// 驗證無卡付款且折抵未超過收款時，正規化只去除對帳狀態的前後空白並更新貨到付款旗標，其餘欄位與來源訂單相同
    @Test
    func applyingPaymentMethodFlags_無卡付款_只正規化對帳狀態與貨到付款旗標() {
        // Given
        let order = makeOrder(reconciliationStatus: "  對帳A  ")
        let flags = PaymentMethodFlags(
            isCardless: true,
            isBankTransfer: false,
            isCashOnDelivery: false
        )
        let expected = makeOrder(reconciliationStatus: "對帳A", isCashOnDelivery: false)

        // When
        let result = order.applyingPaymentMethodFlags(flags)

        // Then
        #expect(result == expected)
    }

    /// 驗證變更狀態時，只替換訂單狀態，其餘欄位與來源訂單相同
    @Test
    func withStatus_變更狀態_只替換訂單狀態其餘不變() {
        // Given
        let order = makeOrder()
        let expected = makeOrder(status: .delivered)

        // When
        let result = order.withStatus(.delivered)

        // Then
        #expect(result == expected)
    }

    /// 驗證變更收款狀態時，只替換收款狀態，其餘欄位與來源訂單相同
    @Test
    func withPaymentReceiptStatus_變更收款狀態_只替換收款狀態其餘不變() {
        // Given
        let order = makeOrder()
        let expected = makeOrder(paymentReceiptStatus: .pending)

        // When
        let result = order.withPaymentReceiptStatus(.pending)

        // Then
        #expect(result == expected)
    }
}

// MARK: - Private Method

private extension LedgerOrderRebuildTests {

    /// 建立每個欄位都是非預設值的訂單，傳入的參數覆寫對應欄位
    ///
    /// - Parameters:
    ///   - id: 訂單識別值
    ///   - customer: 客戶資料
    ///   - status: 訂單狀態
    ///   - currency: 商品幣別
    ///   - date: 訂單日期
    ///   - items: 商品項目
    ///   - itemCost: 商品成本
    ///   - domesticShipping: 國內運費成本
    ///   - internationalShipping: 國際運費成本
    ///   - foreignDomesticShipping: 商品來源國的國內運費成本
    ///   - cardFeeRate: 刷卡手續費比例
    ///   - platformFeeRate: 平台手續費比例
    ///   - paymentFeeRate: 金流手續費比例
    ///   - chargedAmount: 向客戶收取的金額
    ///   - cardlessDeductionAmount: 無卡付款的折抵金額
    ///   - cardlessSupplementAmount: 無卡付款的補款金額
    ///   - orderSource: 訂單來源
    ///   - categories: 商品類別
    ///   - paymentMethod: 付款方式
    ///   - notes: 訂單備註
    ///   - reconciliationStatus: 對帳狀態
    ///   - campaignNames: 所屬開團名稱
    ///   - paymentReceiptStatus: 收款狀態
    ///   - isCashOnDelivery: 是否為貨到付款
    ///   - photos: 訂單照片
    ///   - mergedSourceIDs: 合併前的訂單編號
    ///   - feeEntries: 費用快照
    /// - Returns: 測試用訂單
    func makeOrder(
        id: String = "rebuild-1",
        customer: LedgerCustomer = LedgerCustomer(name: "重建客戶", initials: "RC", tier: .vip),
        status: OrderStatus = .shipping,
        currency: CurrencyCode = .jpy,
        date: Date = Date(timeIntervalSince1970: 1_700_000_000),
        items: [LedgerOrderItem] = [
            LedgerOrderItem(
                id: UUID(0),
                name: "重建商品",
                quantity: 2,
                unitPrice: 500
            ),
        ],
        itemCost: Decimal = 1_000,
        domesticShipping: Decimal = 120,
        internationalShipping: Decimal = 230,
        foreignDomesticShipping: Decimal = 45,
        cardFeeRate: Decimal = 0.015,
        platformFeeRate: Decimal = 0.02,
        paymentFeeRate: Decimal = 0.03,
        chargedAmount: Decimal = 1_000,
        cardlessDeductionAmount: Decimal = 300,
        cardlessSupplementAmount: Decimal = 200,
        orderSource: String = "來源A",
        categories: [String] = ["類別A", "類別B"],
        paymentMethod: String = "付款方式A",
        notes: String = "備註A",
        reconciliationStatus: String = "對帳A",
        campaignNames: [String] = ["開團A", "開團B"],
        paymentReceiptStatus: PaymentReceiptStatus = .received,
        isCashOnDelivery: Bool = true,
        photos: [Data] = [Data([1])],
        mergedSourceIDs: [String] = ["m1"],
        feeEntries: [OrderFeeEntry] = [
            OrderFeeEntry(
                name: "平台手續費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .roundUp,
                value: Decimal.literal("0.05"),
                origin: .orderSource
            ),
            OrderFeeEntry(
                name: "包材費",
                calculation: .fixedAmount,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: 30,
                origin: .other
            ),
        ]
    ) -> LedgerOrder {
        LedgerOrder.fixture(
            id: id,
            customer: customer,
            status: status,
            currency: currency,
            date: date,
            items: items,
            itemCost: itemCost,
            domesticShipping: domesticShipping,
            internationalShipping: internationalShipping,
            foreignDomesticShipping: foreignDomesticShipping,
            cardFeeRate: cardFeeRate,
            platformFeeRate: platformFeeRate,
            paymentFeeRate: paymentFeeRate,
            chargedAmount: chargedAmount,
            cardlessDeductionAmount: cardlessDeductionAmount,
            cardlessSupplementAmount: cardlessSupplementAmount,
            orderSource: orderSource,
            categories: categories,
            paymentMethod: paymentMethod,
            notes: notes,
            reconciliationStatus: reconciliationStatus,
            campaignNames: campaignNames,
            paymentReceiptStatus: paymentReceiptStatus,
            isCashOnDelivery: isCashOnDelivery,
            photos: photos,
            mergedSourceIDs: mergedSourceIDs,
            feeEntries: feeEntries
        )
    }
}
