//
//  OrderRecord.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/2.
//

import Foundation
import SwiftData

/// SwiftData 持久化用的訂單記錄
@Model
final class OrderRecord {

    // MARK: - Properties

    /// 以訂單編號查詢，以日期排序
    #Index<OrderRecord>([\.id], [\.date])

    /// 訂單編號 (領域層級的 stable id)
    var id: String

    /// 客戶資料 (嵌入式 Codable 儲存)
    var customer: LedgerCustomer

    /// 訂單目前狀態
    var status: OrderStatus

    /// 商品原始幣別 (以 ISO 4217 code 字串存放)
    var currency: String

    /// 訂單建立或更新日期
    var date: Date

    /// 商品項目 (嵌入式 Codable 陣列儲存)
    var items: [LedgerOrderItem]

    /// 商品折合 TWD 後的成本
    var itemCost: Decimal

    /// 國內運費成本
    var domesticShipping: Decimal

    /// 國際運費成本
    var internationalShipping: Decimal

    /// 商品來源國當地國內運費成本 (TWD)
    var foreignDomesticShipping: Decimal = 0

    /// 刷卡手續費比例
    var cardFeeRate: Decimal

    /// 平台手續費比例
    var platformFeeRate: Decimal

    /// 金流手續費比例；帶 default 0 走 SwiftData lightweight migration
    var paymentFeeRate: Decimal = 0

    /// 實際向客戶收款的新台幣金額
    var chargedAmount: Decimal

    /// 無卡付款使用的折抵金額 (TWD)
    var cardlessDeductionAmount: Decimal = 0

    /// 無卡付款的補款金額 (TWD)
    var cardlessSupplementAmount: Decimal = 0

    /// 訂單來源
    var orderSource: String = ""

    /// 商品類別清單 (V11 起為字串陣列；至少一個，由編輯流程守門)
    var categories: [String] = []

    /// 付款方式
    var paymentMethod: String = ""

    /// 訂單備註
    var notes: String = ""

    /// 對帳狀態
    @Attribute(originalName: "verificationStatus")
    var reconciliationStatus: String = ""

    /// 歸屬的開團名稱清單 (V11 起為字串陣列；空陣列代表未歸團)
    var campaignNames: [String] = []

    /// 收款狀態的 rawValue (待收款／已收款)
    var paymentReceiptStatus: String = PaymentReceiptStatus.pending.rawValue

    /// 此訂單是否以「貨到付款」類付款方式成立
    var isCashOnDelivery: Bool = false

    /// 訂單照片 (已正規化的 JPEG data，嵌入式 Codable 陣列儲存)
    var photos: [Data] = []

    /// 合併來源訂單編號 (V11 新增)
    var mergedSourceIDs: [String] = []

    /// 費用快照 (V18 新增，嵌入式 Codable 陣列儲存，列舉以原始字串存放)
    var feeEntries: [PersistedFeeEntry] = []

    // MARK: - Init

    /// 依領域型別 ``LedgerOrder`` 建立持久化記錄
    ///
    /// - Parameter order: 對應的領域訂單
    init(order: LedgerOrder) {
        self.id = order.id
        self.customer = order.customer
        self.status = order.status
        self.currency = order.currency.rawValue
        self.date = order.date
        self.items = order.items
        self.itemCost = order.itemCost
        self.domesticShipping = order.domesticShipping
        self.internationalShipping = order.internationalShipping
        self.foreignDomesticShipping = order.foreignDomesticShipping
        self.cardFeeRate = order.cardFeeRate
        self.platformFeeRate = order.platformFeeRate
        self.paymentFeeRate = order.paymentFeeRate
        self.chargedAmount = order.chargedAmount
        self.cardlessDeductionAmount = order.cardlessDeductionAmount
        self.cardlessSupplementAmount = order.cardlessSupplementAmount
        self.orderSource = order.orderSource
        self.categories = order.categories
        self.paymentMethod = order.paymentMethod
        self.notes = order.notes
        self.reconciliationStatus = order.reconciliationStatus
        self.campaignNames = order.campaignNames
        self.paymentReceiptStatus = order.paymentReceiptStatus.rawValue
        self.isCashOnDelivery = order.isCashOnDelivery
        self.photos = order.photos
        self.mergedSourceIDs = order.mergedSourceIDs
        self.feeEntries = order.feeEntries.map(Self.persistedFeeEntry)
    }
}

// MARK: - Computed Properties

extension OrderRecord {

    /// 訂單清單與費用改名共用的預取欄位
    ///
    /// - Note: 新增儲存欄位時要同步加入
    static var propertiesToFetchExcludingPhotos: [PartialKeyPath<OrderRecord>] {
        [
            \.id,
            \.customer,
            \.status,
            \.currency,
            \.date,
            \.items,
            \.itemCost,
            \.domesticShipping,
            \.internationalShipping,
            \.foreignDomesticShipping,
            \.cardFeeRate,
            \.platformFeeRate,
            \.paymentFeeRate,
            \.chargedAmount,
            \.cardlessDeductionAmount,
            \.cardlessSupplementAmount,
            \.orderSource,
            \.categories,
            \.paymentMethod,
            \.notes,
            \.reconciliationStatus,
            \.campaignNames,
            \.paymentReceiptStatus,
            \.isCashOnDelivery,
            \.mergedSourceIDs,
            \.feeEntries,
        ]
    }
}

// MARK: - Internal Method

extension OrderRecord {

    /// 以領域費用快照取代持久化清單
    ///
    /// - Parameter entries: 要寫入的領域費用快照
    func replaceFeeEntries(with entries: [OrderFeeEntry]) {
        feeEntries = entries.map(Self.persistedFeeEntry)
    }

    /// 將 SwiftData 記錄轉回領域型別
    ///
    /// - Parameter includingPhotos: 是否包含照片；清單傳 false，單筆傳 true
    /// - Returns: 對應的 ``LedgerOrder``
    /// - Throws: 收款狀態或費用快照的 rawValue 無法解析時拋出 ``PersistenceError``
    func toDomain(includingPhotos: Bool = true) throws(PersistenceError) -> LedgerOrder {
        guard let receiptStatus = PaymentReceiptStatus(rawValue: paymentReceiptStatus) else {
            throw .fetchFailed(
                underlying: RecordDecodingError(
                    entity: "OrderRecord",
                    identifier: id,
                    field: "paymentReceiptStatus",
                    rawValue: paymentReceiptStatus
                )
            )
        }

        let resolvedFeeEntries = try feeEntries.map { entry throws(PersistenceError) in
            try domainFeeEntry(from: entry)
        }

        return LedgerOrder(
            id: id,
            customer: customer,
            status: status,
            currency: CurrencyCode(rawValue: currency),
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
            paymentReceiptStatus: receiptStatus,
            isCashOnDelivery: isCashOnDelivery,
            photos: includingPhotos ? photos : [],
            mergedSourceIDs: mergedSourceIDs,
            feeEntries: resolvedFeeEntries
        )
    }

    /// 將領域型別的內容套用到本記錄 (用於更新意圖的寫入流程)
    ///
    /// - Parameter order: 來源 ``LedgerOrder``
    func apply(_ order: LedgerOrder) {
        self.customer = order.customer
        self.status = order.status
        self.currency = order.currency.rawValue
        self.date = order.date
        self.items = order.items
        self.itemCost = order.itemCost
        self.domesticShipping = order.domesticShipping
        self.internationalShipping = order.internationalShipping
        self.foreignDomesticShipping = order.foreignDomesticShipping
        self.cardFeeRate = order.cardFeeRate
        self.platformFeeRate = order.platformFeeRate
        self.paymentFeeRate = order.paymentFeeRate
        self.chargedAmount = order.chargedAmount
        self.cardlessDeductionAmount = order.cardlessDeductionAmount
        self.cardlessSupplementAmount = order.cardlessSupplementAmount
        self.orderSource = order.orderSource
        self.categories = order.categories
        self.paymentMethod = order.paymentMethod
        self.notes = order.notes
        self.reconciliationStatus = order.reconciliationStatus
        self.campaignNames = order.campaignNames
        self.paymentReceiptStatus = order.paymentReceiptStatus.rawValue
        self.isCashOnDelivery = order.isCashOnDelivery
        self.mergedSourceIDs = order.mergedSourceIDs
        self.feeEntries = order.feeEntries.map(Self.persistedFeeEntry)
    }
}

// MARK: - Private Method

private extension OrderRecord {

    /// 把領域費用快照轉成持久層自有的形狀，列舉改存原始字串
    ///
    /// - Parameter entry: 領域層的費用快照
    /// - Returns: 對應的持久層費用快照
    static func persistedFeeEntry(_ entry: OrderFeeEntry) -> PersistedFeeEntry {
        PersistedFeeEntry(
            name: entry.name,
            calculation: entry.calculation.rawValue,
            rateBase: entry.rateBase.rawValue,
            rounding: entry.rounding.rawValue,
            value: entry.value,
            origin: entry.origin.rawValue
        )
    }

    /// 把持久層費用快照轉回領域型別；原始字串對不到列舉時丟出錯誤，不靜默略過
    ///
    /// - Parameter entry: 持久層的費用快照
    /// - Returns: 對應的領域費用快照
    /// - Throws: 費用列舉的原始字串無法解析時，丟出帶 `RecordDecodingError` 的
    ///   `.fetchFailed(underlying:)`
    func domainFeeEntry(from entry: PersistedFeeEntry) throws(PersistenceError) -> OrderFeeEntry {
        guard let calculation = FeeCalculation(rawValue: entry.calculation) else {
            throw feeEntryDecodingError(
                field: "feeEntries.calculation",
                rawValue: entry.calculation
            )
        }
        guard let rateBase = FeeRateBase(rawValue: entry.rateBase) else {
            throw feeEntryDecodingError(field: "feeEntries.rateBase", rawValue: entry.rateBase)
        }
        guard let rounding = FeeRounding(rawValue: entry.rounding) else {
            throw feeEntryDecodingError(field: "feeEntries.rounding", rawValue: entry.rounding)
        }
        guard let origin = FeeEntryOrigin(rawValue: entry.origin) else {
            throw feeEntryDecodingError(field: "feeEntries.origin", rawValue: entry.origin)
        }
        return OrderFeeEntry(
            name: entry.name,
            calculation: calculation,
            rateBase: rateBase,
            rounding: rounding,
            value: entry.value,
            origin: origin
        )
    }

    /// 組出費用快照原始字串無法解析的錯誤
    ///
    /// - Parameters:
    ///   - field: 無法解析的欄位名稱
    ///   - rawValue: 無法解析的原始字串
    /// - Returns: 帶 `RecordDecodingError` 診斷欄位的讀取失敗
    func feeEntryDecodingError(field: String, rawValue: String) -> PersistenceError {
        .fetchFailed(
            underlying: RecordDecodingError(
                entity: "OrderRecord",
                identifier: id,
                field: field,
                rawValue: rawValue
            )
        )
    }
}
