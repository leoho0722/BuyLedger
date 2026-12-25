//
//  OrderEditForm.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCoreModel
import BuyLedgerSharedPresentation
import Foundation

/// 訂單表單目前輸入的內容
///
/// - Note: 金額讀不懂時為 `nil`，不提供編輯
struct OrderEditForm: Equatable, Sendable {

    // MARK: - Properties

    /// 客戶名稱
    var customerName: String

    /// 訂單來源名稱；空字串代表尚未選擇
    var orderSource: String

    /// 商品類別名稱
    var categories: [String]

    /// 訂單狀態
    var status: OrderStatus

    /// 幣別代碼
    var currencyCode: String

    /// 訂購日期與時間
    var date: Date

    /// 付款方式名稱；空字串代表尚未選擇
    var paymentMethod: String

    /// 對帳狀態名稱；空字串代表尚未選擇
    var reconciliationStatus: String

    /// 開團名稱；空陣列代表未歸團
    var campaignNames: [String]

    /// 收款狀態
    var paymentReceiptStatus: PaymentReceiptStatus

    /// 商品成本 (TWD)
    var itemCost: Decimal?

    /// 國內運費 (TWD)
    var domesticShipping: Decimal?

    /// 國際運費 (TWD)
    var internationalShipping: Decimal?

    /// 外國國內運費 (TWD)
    var foreignDomesticShipping: Decimal?

    /// 客戶實付 (TWD)
    var chargedAmount: Decimal?

    /// 無卡折抵金額 (TWD)
    var cardlessDeductionAmount: Decimal?

    /// 無卡補款金額 (TWD)
    var cardlessSupplementAmount: Decimal?

    /// 商品明細
    var items: [OrderEditItem]

    /// 訂單來源與付款方式帶入的費用
    var sourceFees: [OrderEditFee]

    /// 其他成本
    var otherFees: [OrderEditFee]

    /// 備註
    var notes: String
}

// MARK: - Init

extension OrderEditForm {

    /// 由共用模組的表單內容建立
    ///
    /// - Parameters:
    ///   - form: 共用模組的表單內容
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(_ form: SharedPresentation.orderedit.OrderEditForm, reader: SharedFieldReader) {
        self.init(
            customerName: form.customerName,
            orderSource: form.orderSource,
            categories: form.categories,
            status: OrderStatus(form.status),
            currencyCode: form.currencyCode,
            date: EpochMilliseconds(form.dateEpochMillis).date,
            paymentMethod: form.paymentMethod,
            reconciliationStatus: form.reconciliationStatus,
            campaignNames: form.campaignNames,
            paymentReceiptStatus: PaymentReceiptStatus(form.paymentReceiptStatus),
            itemCost: reader.decimal(form.itemCost.value, field: "itemCost"),
            domesticShipping: reader.decimal(
                form.domesticShipping.value,
                field: "domesticShipping"
            ),
            internationalShipping: reader.decimal(
                form.internationalShipping.value,
                field: "internationalShipping"
            ),
            foreignDomesticShipping: reader.decimal(
                form.foreignDomesticShipping.value,
                field: "foreignDomesticShipping"
            ),
            chargedAmount: reader.decimal(form.chargedAmount.value, field: "chargedAmount"),
            cardlessDeductionAmount: reader.decimal(
                form.cardlessDeductionAmount.value,
                field: "cardlessDeductionAmount"
            ),
            cardlessSupplementAmount: reader.decimal(
                form.cardlessSupplementAmount.value,
                field: "cardlessSupplementAmount"
            ),
            items: form.items.map { OrderEditItem($0, reader: reader) },
            sourceFees: form.sourceFees.map { OrderEditFee($0, reader: reader) },
            otherFees: form.otherFees.map { OrderEditFee($0, reader: reader) },
            notes: form.notes
        )
    }
}

// MARK: - Computed Properties

extension OrderEditForm {

    /// 是否有讀不懂的數值；畫面看不到原本的內容，不能讓使用者存回去
    var hasUnreadableNumber: Bool {
        let amounts = [
            itemCost,
            domesticShipping,
            internationalShipping,
            foreignDomesticShipping,
            chargedAmount,
            cardlessDeductionAmount,
            cardlessSupplementAmount,
        ]
        return amounts.contains(nil)
            || items.contains { $0.quantity == nil || $0.unitPrice == nil }
            || (sourceFees + otherFees).contains { $0.value == nil }
    }
}

// MARK: - Internal Method

extension OrderEditForm {

    /// 把商品列的位置換成商品的識別值
    ///
    /// - Parameter offsets: 商品列的位置
    /// - Returns: 依列順序的商品識別值
    func itemIDs(at offsets: IndexSet) -> [String] {
        offsets.map { items[$0].id }
    }
}

#if DEBUG

extension OrderEditForm {

    /// Preview 與測試使用的空白新訂單
    static var sample: Self {
        Self(
            customerName: "",
            orderSource: "",
            categories: [],
            status: .quoting,
            currencyCode: "TWD",
            date: Date(timeIntervalSince1970: 1_776_000_000),
            paymentMethod: "",
            reconciliationStatus: "",
            campaignNames: [],
            paymentReceiptStatus: .pending,
            itemCost: 0,
            domesticShipping: 0,
            internationalShipping: 0,
            foreignDomesticShipping: 0,
            chargedAmount: 0,
            cardlessDeductionAmount: 0,
            cardlessSupplementAmount: 0,
            items: [],
            sourceFees: [],
            otherFees: [],
            notes: ""
        )
    }
}

#endif
