//
//  BuyLedgerSchema.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/23.
//

import Foundation
import SwiftData

/// BuyLedger SwiftData schema 的版本化定義
enum BuyLedgerSchemaV15: VersionedSchema {

    // MARK: - Properties

    /// 版本識別
    static var versionIdentifier: Schema.Version {
        Schema.Version(15, 0, 0)
    }

    /// 此版本使用的 SwiftData model；改動中的型別使用本版本凍結的影子
    static var models: [any PersistentModel.Type] {
        [
            OrderRecord.self,
            CategoryRecord.self,
            BuyLedgerSchemaV15.PaymentMethodRecord.self,
            CurrencyMetadataRecord.self,
            BuyLedgerSchemaV15.OrderSourceRecord.self,
            VerificationStatusRecord.self,
            CampaignRecord.self,
            SyncMeta.self,
            SyncQueueItem.self,
            CampaignReminderRecord.self,
        ]
    }

    // MARK: - Nested Types

    /// V15 的 OrderRecord 影子；保留 verificationStatus 欄位名稱，runtime 不讀寫
    @Model
    final class OrderRecord {

        /// 訂單識別碼
        var id: String

        /// 客戶資料
        var customer: LedgerCustomer

        /// 訂單狀態
        var status: OrderStatus

        /// 商品原始幣別
        var currency: String

        /// 訂單建立或更新日期
        var date: Date

        /// 商品項目
        var items: [LedgerOrderItem]

        /// 商品成本
        var itemCost: Decimal

        /// 國內運費成本
        var domesticShipping: Decimal

        /// 國際運費成本
        var internationalShipping: Decimal

        /// 商品來源國當地國內運費成本
        var foreignDomesticShipping: Decimal = 0

        /// 刷卡手續費比例
        var cardFeeRate: Decimal

        /// 平台手續費比例
        var platformFeeRate: Decimal

        /// 金流手續費比例
        var paymentFeeRate: Decimal = 0

        /// 實際收款金額
        var chargedAmount: Decimal

        /// 無卡付款折抵金額
        var cardlessDeductionAmount: Decimal = 0

        /// 無卡付款補款金額
        var cardlessSupplementAmount: Decimal = 0

        /// 訂單來源
        var orderSource: String = ""

        /// 商品類別清單
        var categories: [String] = []

        /// 付款方式
        var paymentMethod: String = ""

        /// 訂單備註
        var notes: String = ""

        /// V15 的對帳狀態欄位
        var verificationStatus: String = ""

        /// 歸屬的開團名稱清單
        var campaignNames: [String] = []

        /// 收款狀態的原始值
        var paymentReceiptStatus: String = PaymentReceiptStatus.pending.rawValue

        /// 是否以貨到付款方式成立
        var isCashOnDelivery: Bool = false

        /// 訂單照片
        var photos: [Data] = []

        /// 合併來源訂單編號
        var mergedSourceIDs: [String] = []

        /// 依原始欄位建立 V15 的影子記錄
        ///
        /// - Parameters:
        ///   - id: 訂單識別碼
        ///   - customer: 客戶資料
        ///   - status: 訂單狀態
        ///   - currency: 商品原始幣別代碼
        ///   - date: 訂單建立或更新日期
        ///   - items: 商品項目
        ///   - itemCost: 商品成本
        ///   - domesticShipping: 國內運費成本
        ///   - internationalShipping: 國際運費成本
        ///   - foreignDomesticShipping: 商品來源國當地國內運費成本
        ///   - cardFeeRate: 刷卡手續費比例
        ///   - platformFeeRate: 平台手續費比例
        ///   - paymentFeeRate: 金流手續費比例
        ///   - chargedAmount: 實際收款金額
        ///   - cardlessDeductionAmount: 無卡付款折抵金額
        ///   - cardlessSupplementAmount: 無卡付款補款金額
        ///   - orderSource: 訂單來源
        ///   - categories: 商品類別清單
        ///   - paymentMethod: 付款方式
        ///   - notes: 訂單備註
        ///   - verificationStatus: 對帳狀態
        ///   - campaignNames: 歸屬的開團名稱清單
        ///   - paymentReceiptStatus: 收款狀態的原始值
        ///   - isCashOnDelivery: 是否以貨到付款方式成立
        ///   - photos: 訂單照片
        ///   - mergedSourceIDs: 合併來源訂單編號
        init(
            id: String,
            customer: LedgerCustomer,
            status: OrderStatus,
            currency: String,
            date: Date,
            items: [LedgerOrderItem],
            itemCost: Decimal,
            domesticShipping: Decimal,
            internationalShipping: Decimal,
            foreignDomesticShipping: Decimal,
            cardFeeRate: Decimal,
            platformFeeRate: Decimal,
            paymentFeeRate: Decimal,
            chargedAmount: Decimal,
            cardlessDeductionAmount: Decimal,
            cardlessSupplementAmount: Decimal,
            orderSource: String,
            categories: [String],
            paymentMethod: String,
            notes: String,
            verificationStatus: String,
            campaignNames: [String],
            paymentReceiptStatus: String,
            isCashOnDelivery: Bool,
            photos: [Data],
            mergedSourceIDs: [String]
        ) {
            self.id = id
            self.customer = customer
            self.status = status
            self.currency = currency
            self.date = date
            self.items = items
            self.itemCost = itemCost
            self.domesticShipping = domesticShipping
            self.internationalShipping = internationalShipping
            self.foreignDomesticShipping = foreignDomesticShipping
            self.cardFeeRate = cardFeeRate
            self.platformFeeRate = platformFeeRate
            self.paymentFeeRate = paymentFeeRate
            self.chargedAmount = chargedAmount
            self.cardlessDeductionAmount = cardlessDeductionAmount
            self.cardlessSupplementAmount = cardlessSupplementAmount
            self.orderSource = orderSource
            self.categories = categories
            self.paymentMethod = paymentMethod
            self.notes = notes
            self.verificationStatus = verificationStatus
            self.campaignNames = campaignNames
            self.paymentReceiptStatus = paymentReceiptStatus
            self.isCashOnDelivery = isCashOnDelivery
            self.photos = photos
            self.mergedSourceIDs = mergedSourceIDs
        }
    }

    /// V15 的付款方式主檔影子；僅為保住該版本指紋而凍結，勿新增讀寫
    @Model
    final class PaymentMethodRecord {

        /// 以付款方式名稱建立索引，供查詢與更新
        #Index<PaymentMethodRecord>([\.name])

        /// 付款方式名稱；同時作為 upsert 識別值
        var name: String

        /// 是否屬於「無卡」類付款方式 (例如「無卡」「無卡存款」)
        var isCardless: Bool = false

        /// 是否屬於「銀行匯款」類付款方式
        var isBankTransfer: Bool = false

        /// 是否屬於「貨到付款」類付款方式
        var isCashOnDelivery: Bool = false

        /// 依原始欄位建立 V15 的付款方式影子記錄
        ///
        /// - Parameters:
        ///   - name: 付款方式名稱
        ///   - isCardless: 是否屬於無卡類付款方式
        ///   - isBankTransfer: 是否屬於銀行匯款類付款方式
        ///   - isCashOnDelivery: 是否屬於貨到付款類付款方式
        init(
            name: String,
            isCardless: Bool = false,
            isBankTransfer: Bool = false,
            isCashOnDelivery: Bool = false
        ) {
            self.name = name
            self.isCardless = isCardless
            self.isBankTransfer = isBankTransfer
            self.isCashOnDelivery = isCashOnDelivery
        }
    }

    /// V15 的訂單來源主檔影子；僅為保住該版本指紋而凍結，勿新增讀寫
    @Model
    final class OrderSourceRecord {

        /// 以訂單來源名稱建立索引，供查詢與更新
        #Index<OrderSourceRecord>([\.name])

        /// 訂單來源名稱；同時作為 upsert 識別值
        var name: String

        /// 依名稱建立 V15 的訂單來源影子記錄
        ///
        /// - Parameter name: 訂單來源名稱
        init(name: String) {
            self.name = name
        }
    }

    /// V15 的對帳狀態主檔影子；V16 改名為 ReconciliationStatusRecord，runtime 不讀寫
    @Model
    final class VerificationStatusRecord {

        /// 主檔名稱
        var name: String

        /// 依名稱建立 V15 的影子記錄
        ///
        /// - Parameter name: 主檔名稱
        init(name: String) {
            self.name = name
        }
    }

    /// V15 的 SyncMeta 影子；只供遷移使用，runtime 不讀寫
    @Model
    final class SyncMeta {

        /// 被同步的資料識別碼
        var entityID: String

        /// 資料集合名稱
        var collection: String

        /// 欄位時鐘的 JSON 文字
        var fieldClocksJSON: String

        /// 有異動的欄位名稱
        var dirtyFields: [String]

        /// 是否標記為刪除
        var deleteTombstone: Bool

        /// 刪除操作的時鐘
        var deleteClock: String

        /// 待處理狀態的原始值
        var pendingStateRaw: String

        /// 重試次數
        var retryCount: Int

        /// 最近發出的 HLC
        var lastIssuedHLC: String

        /// 待送出的遠端資料 JSON
        var pendingRemoteJSON: String

        /// 照片參照的 JSON 文字
        var photoRefsJSON: String

        /// 依同步狀態建立 V15 的影子記錄
        ///
        /// - Parameters:
        ///   - entityID: 被同步的資料識別碼
        ///   - collection: 資料集合名稱
        ///   - fieldClocksJSON: 欄位時鐘的 JSON 文字
        ///   - dirtyFields: 有異動的欄位名稱
        ///   - deleteTombstone: 是否標記為刪除
        ///   - deleteClock: 刪除操作的時鐘
        ///   - pendingStateRaw: 待處理狀態的原始值
        ///   - retryCount: 重試次數
        ///   - lastIssuedHLC: 最近發出的 HLC
        ///   - pendingRemoteJSON: 待送出的遠端資料 JSON
        ///   - photoRefsJSON: 照片參照的 JSON 文字
        init(
            entityID: String,
            collection: String,
            fieldClocksJSON: String = "{}",
            dirtyFields: [String] = [],
            deleteTombstone: Bool = false,
            deleteClock: String = "",
            pendingStateRaw: String = "synced",
            retryCount: Int = 0,
            lastIssuedHLC: String = "",
            pendingRemoteJSON: String = "{}",
            photoRefsJSON: String = "[]"
        ) {
            self.entityID = entityID
            self.collection = collection
            self.fieldClocksJSON = fieldClocksJSON
            self.dirtyFields = dirtyFields
            self.deleteTombstone = deleteTombstone
            self.deleteClock = deleteClock
            self.pendingStateRaw = pendingStateRaw
            self.retryCount = retryCount
            self.lastIssuedHLC = lastIssuedHLC
            self.pendingRemoteJSON = pendingRemoteJSON
            self.photoRefsJSON = photoRefsJSON
        }
    }

    /// V15 的 SyncQueueItem 影子；只供遷移使用，勿加入 runtime 讀寫
    @Model
    final class SyncQueueItem {

        /// 操作識別碼
        var opID: String

        /// 被同步的資料識別碼
        var entityID: String

        /// 資料集合名稱
        var collection: String

        /// 操作類型的原始值
        var opRaw: String

        /// 異動欄位的 JSON 文字
        var changedFieldsJSON: String

        /// 欄位時鐘的 JSON 文字
        var fieldClocksJSON: String

        /// 已嘗試次數
        var attempts: Int

        /// 加入佇列的時間
        var enqueuedAt: Date

        /// 依同步操作建立 V15 的影子記錄
        ///
        /// - Parameters:
        ///   - opID: 操作識別碼
        ///   - entityID: 被同步的資料識別碼
        ///   - collection: 資料集合名稱
        ///   - opRaw: 操作類型的原始值
        ///   - changedFieldsJSON: 異動欄位的 JSON 文字
        ///   - fieldClocksJSON: 欄位時鐘的 JSON 文字
        ///   - attempts: 已嘗試次數
        ///   - enqueuedAt: 加入佇列的時間
        init(
            opID: String,
            entityID: String,
            collection: String,
            opRaw: String,
            changedFieldsJSON: String,
            fieldClocksJSON: String,
            attempts: Int = 0,
            enqueuedAt: Date
        ) {
            self.opID = opID
            self.entityID = entityID
            self.collection = collection
            self.opRaw = opRaw
            self.changedFieldsJSON = changedFieldsJSON
            self.fieldClocksJSON = fieldClocksJSON
            self.attempts = attempts
            self.enqueuedAt = enqueuedAt
        }
    }
}

/// V16 schema：把對帳狀態的程式識別字由 verification 對齊為 reconciliation
enum BuyLedgerSchemaV16: VersionedSchema {

    // MARK: - Properties

    /// 版本識別
    static var versionIdentifier: Schema.Version {
        Schema.Version(16, 0, 0)
    }

    /// 此版本使用的 SwiftData model；改動中的型別使用本版本凍結的影子
    static var models: [any PersistentModel.Type] {
        [
            OrderRecord.self,
            CategoryRecord.self,
            BuyLedgerSchemaV16.PaymentMethodRecord.self,
            CurrencyMetadataRecord.self,
            BuyLedgerSchemaV16.OrderSourceRecord.self,
            ReconciliationStatusRecord.self,
            CampaignRecord.self,
            SyncMeta.self,
            SyncQueueItem.self,
            CampaignReminderRecord.self,
        ]
    }

    // MARK: - Nested Types

    /// V16 的 OrderRecord 影子；保留 V17 前的資料形狀，runtime 不讀寫
    @Model
    final class OrderRecord {

        /// 訂單識別碼
        var id: String

        /// 客戶資料
        var customer: LedgerCustomer

        /// 訂單狀態
        var status: OrderStatus

        /// 商品原始幣別
        var currency: String

        /// 訂單建立或更新日期
        var date: Date

        /// 商品項目
        var items: [LedgerOrderItem]

        /// 商品成本
        var itemCost: Decimal

        /// 國內運費成本
        var domesticShipping: Decimal

        /// 國際運費成本
        var internationalShipping: Decimal

        /// 商品來源國當地國內運費成本
        var foreignDomesticShipping: Decimal = 0

        /// 刷卡手續費比例
        var cardFeeRate: Decimal

        /// 平台手續費比例
        var platformFeeRate: Decimal

        /// 金流手續費比例
        var paymentFeeRate: Decimal = 0

        /// 實際收款金額
        var chargedAmount: Decimal

        /// 無卡付款折抵金額
        var cardlessDeductionAmount: Decimal = 0

        /// 無卡付款補款金額
        var cardlessSupplementAmount: Decimal = 0

        /// 訂單來源
        var orderSource: String = ""

        /// 商品類別清單
        var categories: [String] = []

        /// 付款方式
        var paymentMethod: String = ""

        /// 訂單備註
        var notes: String = ""

        /// V16 的對帳狀態欄位
        @Attribute(originalName: "verificationStatus")
        var reconciliationStatus: String = ""

        /// 歸屬的開團名稱清單
        var campaignNames: [String] = []

        /// 收款狀態的原始值
        var paymentReceiptStatus: String = PaymentReceiptStatus.pending.rawValue

        /// 是否以貨到付款方式成立
        var isCashOnDelivery: Bool = false

        /// 訂單照片
        var photos: [Data] = []

        /// 合併來源訂單編號
        var mergedSourceIDs: [String] = []

        /// 依原始欄位建立 V16 的影子記錄
        ///
        /// - Parameters:
        ///   - id: 訂單識別碼
        ///   - customer: 客戶資料
        ///   - status: 訂單狀態
        ///   - currency: 商品原始幣別代碼
        ///   - date: 訂單建立或更新日期
        ///   - items: 商品項目
        ///   - itemCost: 商品成本
        ///   - domesticShipping: 國內運費成本
        ///   - internationalShipping: 國際運費成本
        ///   - foreignDomesticShipping: 商品來源國當地國內運費成本
        ///   - cardFeeRate: 刷卡手續費比例
        ///   - platformFeeRate: 平台手續費比例
        ///   - paymentFeeRate: 金流手續費比例
        ///   - chargedAmount: 實際收款金額
        ///   - cardlessDeductionAmount: 無卡付款折抵金額
        ///   - cardlessSupplementAmount: 無卡付款補款金額
        ///   - orderSource: 訂單來源
        ///   - categories: 商品類別清單
        ///   - paymentMethod: 付款方式
        ///   - notes: 訂單備註
        ///   - reconciliationStatus: 對帳狀態
        ///   - campaignNames: 歸屬的開團名稱清單
        ///   - paymentReceiptStatus: 收款狀態的原始值
        ///   - isCashOnDelivery: 是否以貨到付款方式成立
        ///   - photos: 訂單照片
        ///   - mergedSourceIDs: 合併來源訂單編號
        init(
            id: String,
            customer: LedgerCustomer,
            status: OrderStatus,
            currency: String,
            date: Date,
            items: [LedgerOrderItem],
            itemCost: Decimal,
            domesticShipping: Decimal,
            internationalShipping: Decimal,
            foreignDomesticShipping: Decimal,
            cardFeeRate: Decimal,
            platformFeeRate: Decimal,
            paymentFeeRate: Decimal,
            chargedAmount: Decimal,
            cardlessDeductionAmount: Decimal,
            cardlessSupplementAmount: Decimal,
            orderSource: String,
            categories: [String],
            paymentMethod: String,
            notes: String,
            reconciliationStatus: String,
            campaignNames: [String],
            paymentReceiptStatus: String,
            isCashOnDelivery: Bool,
            photos: [Data],
            mergedSourceIDs: [String]
        ) {
            self.id = id
            self.customer = customer
            self.status = status
            self.currency = currency
            self.date = date
            self.items = items
            self.itemCost = itemCost
            self.domesticShipping = domesticShipping
            self.internationalShipping = internationalShipping
            self.foreignDomesticShipping = foreignDomesticShipping
            self.cardFeeRate = cardFeeRate
            self.platformFeeRate = platformFeeRate
            self.paymentFeeRate = paymentFeeRate
            self.chargedAmount = chargedAmount
            self.cardlessDeductionAmount = cardlessDeductionAmount
            self.cardlessSupplementAmount = cardlessSupplementAmount
            self.orderSource = orderSource
            self.categories = categories
            self.paymentMethod = paymentMethod
            self.notes = notes
            self.reconciliationStatus = reconciliationStatus
            self.campaignNames = campaignNames
            self.paymentReceiptStatus = paymentReceiptStatus
            self.isCashOnDelivery = isCashOnDelivery
            self.photos = photos
            self.mergedSourceIDs = mergedSourceIDs
        }
    }

    /// V16 的付款方式主檔影子；僅為保住該版本指紋而凍結，勿新增讀寫
    @Model
    final class PaymentMethodRecord {

        /// 以付款方式名稱建立索引，供查詢與更新
        #Index<PaymentMethodRecord>([\.name])

        /// 付款方式名稱；同時作為 upsert 識別值
        var name: String

        /// 是否屬於「無卡」類付款方式 (例如「無卡」「無卡存款」)
        var isCardless: Bool = false

        /// 是否屬於「銀行匯款」類付款方式
        var isBankTransfer: Bool = false

        /// 是否屬於「貨到付款」類付款方式
        var isCashOnDelivery: Bool = false

        /// 依原始欄位建立 V16 的付款方式影子記錄
        ///
        /// - Parameters:
        ///   - name: 付款方式名稱
        ///   - isCardless: 是否屬於無卡類付款方式
        ///   - isBankTransfer: 是否屬於銀行匯款類付款方式
        ///   - isCashOnDelivery: 是否屬於貨到付款類付款方式
        init(
            name: String,
            isCardless: Bool = false,
            isBankTransfer: Bool = false,
            isCashOnDelivery: Bool = false
        ) {
            self.name = name
            self.isCardless = isCardless
            self.isBankTransfer = isBankTransfer
            self.isCashOnDelivery = isCashOnDelivery
        }
    }

    /// V16 的訂單來源主檔影子；僅為保住該版本指紋而凍結，勿新增讀寫
    @Model
    final class OrderSourceRecord {

        /// 以訂單來源名稱建立索引，供查詢與更新
        #Index<OrderSourceRecord>([\.name])

        /// 訂單來源名稱；同時作為 upsert 識別值
        var name: String

        /// 依名稱建立 V16 的訂單來源影子記錄
        ///
        /// - Parameter name: 訂單來源名稱
        init(name: String) {
            self.name = name
        }
    }

    /// V16 的 SyncMeta 影子；只供遷移使用，runtime 不讀寫
    @Model
    final class SyncMeta {

        /// 被同步的資料識別碼
        var entityID: String

        /// 資料集合名稱
        var collection: String

        /// 欄位時鐘的 JSON 文字
        var fieldClocksJSON: String

        /// 有異動的欄位名稱
        var dirtyFields: [String]

        /// 是否標記為刪除
        var deleteTombstone: Bool

        /// 刪除操作的時鐘
        var deleteClock: String

        /// 待處理狀態的原始值
        var pendingStateRaw: String

        /// 重試次數
        var retryCount: Int

        /// 最近發出的 HLC
        var lastIssuedHLC: String

        /// 待送出的遠端資料 JSON
        var pendingRemoteJSON: String

        /// 照片參照的 JSON 文字
        var photoRefsJSON: String

        /// 依同步狀態建立 V16 的影子記錄
        ///
        /// - Parameters:
        ///   - entityID: 被同步的資料識別碼
        ///   - collection: 資料集合名稱
        ///   - fieldClocksJSON: 欄位時鐘的 JSON 文字
        ///   - dirtyFields: 有異動的欄位名稱
        ///   - deleteTombstone: 是否標記為刪除
        ///   - deleteClock: 刪除操作的時鐘
        ///   - pendingStateRaw: 待處理狀態的原始值
        ///   - retryCount: 重試次數
        ///   - lastIssuedHLC: 最近發出的 HLC
        ///   - pendingRemoteJSON: 待送出的遠端資料 JSON
        ///   - photoRefsJSON: 照片參照的 JSON 文字
        init(
            entityID: String,
            collection: String,
            fieldClocksJSON: String = "{}",
            dirtyFields: [String] = [],
            deleteTombstone: Bool = false,
            deleteClock: String = "",
            pendingStateRaw: String = "synced",
            retryCount: Int = 0,
            lastIssuedHLC: String = "",
            pendingRemoteJSON: String = "{}",
            photoRefsJSON: String = "[]"
        ) {
            self.entityID = entityID
            self.collection = collection
            self.fieldClocksJSON = fieldClocksJSON
            self.dirtyFields = dirtyFields
            self.deleteTombstone = deleteTombstone
            self.deleteClock = deleteClock
            self.pendingStateRaw = pendingStateRaw
            self.retryCount = retryCount
            self.lastIssuedHLC = lastIssuedHLC
            self.pendingRemoteJSON = pendingRemoteJSON
            self.photoRefsJSON = photoRefsJSON
        }
    }

    /// V16 的 SyncQueueItem 影子；只供遷移使用，勿加入 runtime 讀寫
    @Model
    final class SyncQueueItem {

        /// 操作識別碼
        var opID: String

        /// 被同步的資料識別碼
        var entityID: String

        /// 資料集合名稱
        var collection: String

        /// 操作類型的原始值
        var opRaw: String

        /// 異動欄位的 JSON 文字
        var changedFieldsJSON: String

        /// 欄位時鐘的 JSON 文字
        var fieldClocksJSON: String

        /// 已嘗試次數
        var attempts: Int

        /// 加入佇列的時間
        var enqueuedAt: Date

        /// 依同步操作建立 V16 的影子記錄
        ///
        /// - Parameters:
        ///   - opID: 操作識別碼
        ///   - entityID: 被同步的資料識別碼
        ///   - collection: 資料集合名稱
        ///   - opRaw: 操作類型的原始值
        ///   - changedFieldsJSON: 異動欄位的 JSON 文字
        ///   - fieldClocksJSON: 欄位時鐘的 JSON 文字
        ///   - attempts: 已嘗試次數
        ///   - enqueuedAt: 加入佇列的時間
        init(
            opID: String,
            entityID: String,
            collection: String,
            opRaw: String,
            changedFieldsJSON: String,
            fieldClocksJSON: String,
            attempts: Int = 0,
            enqueuedAt: Date
        ) {
            self.opID = opID
            self.entityID = entityID
            self.collection = collection
            self.opRaw = opRaw
            self.changedFieldsJSON = changedFieldsJSON
            self.fieldClocksJSON = fieldClocksJSON
            self.attempts = attempts
            self.enqueuedAt = enqueuedAt
        }
    }
}

/// V17 schema：移除兩張恆空同步表後的保留版本；訂單、訂單來源與付款方式使用本版本凍結的影子
enum BuyLedgerSchemaV17: VersionedSchema {

    // MARK: - Properties

    /// 版本識別
    static var versionIdentifier: Schema.Version {
        Schema.Version(17, 0, 0)
    }

    /// 此版本使用的 SwiftData model；改動中的型別使用本版本凍結的影子
    static var models: [any PersistentModel.Type] {
        [
            BuyLedgerSchemaV17.OrderRecord.self,
            CategoryRecord.self,
            BuyLedgerSchemaV17.PaymentMethodRecord.self,
            CurrencyMetadataRecord.self,
            BuyLedgerSchemaV17.OrderSourceRecord.self,
            ReconciliationStatusRecord.self,
            CampaignRecord.self,
            CampaignReminderRecord.self,
        ]
    }

    // MARK: - Nested Types

    /// V17 的 OrderRecord 影子；保留 V18 前的資料形狀 (含訂單編號與日期兩個單欄索引)，runtime 不讀寫
    @Model
    final class OrderRecord {

        /// 以訂單編號查詢，以日期排序
        #Index<OrderRecord>([\.id], [\.date])

        /// 訂單識別碼
        var id: String

        /// 客戶資料
        var customer: LedgerCustomer

        /// 訂單狀態
        var status: OrderStatus

        /// 商品原始幣別
        var currency: String

        /// 訂單建立或更新日期
        var date: Date

        /// 商品項目
        var items: [LedgerOrderItem]

        /// 商品成本
        var itemCost: Decimal

        /// 國內運費成本
        var domesticShipping: Decimal

        /// 國際運費成本
        var internationalShipping: Decimal

        /// 商品來源國當地國內運費成本
        var foreignDomesticShipping: Decimal = 0

        /// 刷卡手續費比例
        var cardFeeRate: Decimal

        /// 平台手續費比例
        var platformFeeRate: Decimal

        /// 金流手續費比例
        var paymentFeeRate: Decimal = 0

        /// 實際收款金額
        var chargedAmount: Decimal

        /// 無卡付款折抵金額
        var cardlessDeductionAmount: Decimal = 0

        /// 無卡付款補款金額
        var cardlessSupplementAmount: Decimal = 0

        /// 訂單來源
        var orderSource: String = ""

        /// 商品類別清單
        var categories: [String] = []

        /// 付款方式
        var paymentMethod: String = ""

        /// 訂單備註
        var notes: String = ""

        /// V17 的對帳狀態欄位
        @Attribute(originalName: "verificationStatus")
        var reconciliationStatus: String = ""

        /// 歸屬的開團名稱清單
        var campaignNames: [String] = []

        /// 收款狀態的原始值
        var paymentReceiptStatus: String = PaymentReceiptStatus.pending.rawValue

        /// 是否以貨到付款方式成立
        var isCashOnDelivery: Bool = false

        /// 訂單照片
        var photos: [Data] = []

        /// 合併來源訂單編號
        var mergedSourceIDs: [String] = []

        /// 依原始欄位建立 V17 的影子記錄
        ///
        /// - Parameters:
        ///   - id: 訂單識別碼
        ///   - customer: 客戶資料
        ///   - status: 訂單狀態
        ///   - currency: 商品原始幣別代碼
        ///   - date: 訂單建立或更新日期
        ///   - items: 商品項目
        ///   - itemCost: 商品成本
        ///   - domesticShipping: 國內運費成本
        ///   - internationalShipping: 國際運費成本
        ///   - foreignDomesticShipping: 商品來源國當地國內運費成本
        ///   - cardFeeRate: 刷卡手續費比例
        ///   - platformFeeRate: 平台手續費比例
        ///   - paymentFeeRate: 金流手續費比例
        ///   - chargedAmount: 實際收款金額
        ///   - cardlessDeductionAmount: 無卡付款折抵金額
        ///   - cardlessSupplementAmount: 無卡付款補款金額
        ///   - orderSource: 訂單來源
        ///   - categories: 商品類別清單
        ///   - paymentMethod: 付款方式
        ///   - notes: 訂單備註
        ///   - reconciliationStatus: 對帳狀態
        ///   - campaignNames: 歸屬的開團名稱清單
        ///   - paymentReceiptStatus: 收款狀態的原始值
        ///   - isCashOnDelivery: 是否以貨到付款方式成立
        ///   - photos: 訂單照片
        ///   - mergedSourceIDs: 合併來源訂單編號
        init(
            id: String,
            customer: LedgerCustomer,
            status: OrderStatus,
            currency: String,
            date: Date,
            items: [LedgerOrderItem],
            itemCost: Decimal,
            domesticShipping: Decimal,
            internationalShipping: Decimal,
            foreignDomesticShipping: Decimal,
            cardFeeRate: Decimal,
            platformFeeRate: Decimal,
            paymentFeeRate: Decimal,
            chargedAmount: Decimal,
            cardlessDeductionAmount: Decimal,
            cardlessSupplementAmount: Decimal,
            orderSource: String,
            categories: [String],
            paymentMethod: String,
            notes: String,
            reconciliationStatus: String,
            campaignNames: [String],
            paymentReceiptStatus: String,
            isCashOnDelivery: Bool,
            photos: [Data],
            mergedSourceIDs: [String]
        ) {
            self.id = id
            self.customer = customer
            self.status = status
            self.currency = currency
            self.date = date
            self.items = items
            self.itemCost = itemCost
            self.domesticShipping = domesticShipping
            self.internationalShipping = internationalShipping
            self.foreignDomesticShipping = foreignDomesticShipping
            self.cardFeeRate = cardFeeRate
            self.platformFeeRate = platformFeeRate
            self.paymentFeeRate = paymentFeeRate
            self.chargedAmount = chargedAmount
            self.cardlessDeductionAmount = cardlessDeductionAmount
            self.cardlessSupplementAmount = cardlessSupplementAmount
            self.orderSource = orderSource
            self.categories = categories
            self.paymentMethod = paymentMethod
            self.notes = notes
            self.reconciliationStatus = reconciliationStatus
            self.campaignNames = campaignNames
            self.paymentReceiptStatus = paymentReceiptStatus
            self.isCashOnDelivery = isCashOnDelivery
            self.photos = photos
            self.mergedSourceIDs = mergedSourceIDs
        }
    }

    /// V17 的付款方式主檔影子；僅為保住該版本指紋而凍結，runtime 不讀寫
    @Model
    final class PaymentMethodRecord {

        /// 以付款方式名稱建立索引，供查詢與更新
        #Index<PaymentMethodRecord>([\.name])

        /// 付款方式名稱；同時作為 upsert 識別值
        var name: String

        /// 是否屬於「無卡」類付款方式 (例如「無卡」「無卡存款」)
        var isCardless: Bool = false

        /// 是否屬於「銀行匯款」類付款方式
        var isBankTransfer: Bool = false

        /// 是否屬於「貨到付款」類付款方式
        var isCashOnDelivery: Bool = false

        /// 依原始欄位建立 V17 的付款方式影子記錄
        ///
        /// - Parameters:
        ///   - name: 付款方式名稱
        ///   - isCardless: 是否屬於無卡類付款方式
        ///   - isBankTransfer: 是否屬於銀行匯款類付款方式
        ///   - isCashOnDelivery: 是否屬於貨到付款類付款方式
        init(
            name: String,
            isCardless: Bool = false,
            isBankTransfer: Bool = false,
            isCashOnDelivery: Bool = false
        ) {
            self.name = name
            self.isCardless = isCardless
            self.isBankTransfer = isBankTransfer
            self.isCashOnDelivery = isCashOnDelivery
        }
    }

    /// V17 的訂單來源主檔影子；僅為保住該版本指紋而凍結，runtime 不讀寫
    @Model
    final class OrderSourceRecord {

        /// 以訂單來源名稱建立索引，供查詢與更新
        #Index<OrderSourceRecord>([\.name])

        /// 訂單來源名稱；同時作為 upsert 識別值
        var name: String

        /// 依名稱建立 V17 的訂單來源影子記錄
        ///
        /// - Parameter name: 訂單來源名稱
        init(name: String) {
            self.name = name
        }
    }
}

/// V18 schema：新增費用項目主檔、訂單來源設定與訂單費用快照；V19 前的保留版本，訂單與付款方式使用本版本凍結的影子
enum BuyLedgerSchemaV18: VersionedSchema {

    // MARK: - Properties

    /// 版本識別
    static var versionIdentifier: Schema.Version {
        Schema.Version(18, 0, 0)
    }

    /// 此版本使用的 SwiftData model；改動中的型別使用本版本凍結的影子
    static var models: [any PersistentModel.Type] {
        [
            BuyLedgerSchemaV18.OrderRecord.self,
            CategoryRecord.self,
            BuyLedgerSchemaV18.PaymentMethodRecord.self,
            CurrencyMetadataRecord.self,
            OrderSourceRecord.self,
            ReconciliationStatusRecord.self,
            CampaignRecord.self,
            CampaignReminderRecord.self,
            FeeItemRecord.self,
        ]
    }

    // MARK: - Nested Types

    /// V18 的 OrderRecord 影子；保留 V19 移除舊欄位前的資料形狀，只供遷移與回填使用，App 執行期間不讀寫
    @Model
    final class OrderRecord {

        /// 以訂單編號查詢，以日期排序
        #Index<OrderRecord>([\.id], [\.date])

        /// 訂單識別碼
        var id: String

        /// 客戶資料
        var customer: LedgerCustomer

        /// 訂單狀態
        var status: OrderStatus

        /// 商品原始幣別
        var currency: String

        /// 訂單建立或更新日期
        var date: Date

        /// 商品項目
        var items: [LedgerOrderItem]

        /// 商品成本
        var itemCost: Decimal

        /// 國內運費成本
        var domesticShipping: Decimal

        /// 國際運費成本
        var internationalShipping: Decimal

        /// 商品來源國當地國內運費成本
        var foreignDomesticShipping: Decimal = 0

        /// 刷卡手續費比例
        var cardFeeRate: Decimal

        /// 平台手續費比例
        var platformFeeRate: Decimal

        /// 金流手續費比例
        var paymentFeeRate: Decimal = 0

        /// 實際收款金額
        var chargedAmount: Decimal

        /// 無卡付款折抵金額
        var cardlessDeductionAmount: Decimal = 0

        /// 無卡付款補款金額
        var cardlessSupplementAmount: Decimal = 0

        /// 訂單來源
        var orderSource: String = ""

        /// 商品類別清單
        var categories: [String] = []

        /// 付款方式
        var paymentMethod: String = ""

        /// 訂單備註
        var notes: String = ""

        /// V18 的對帳狀態欄位
        @Attribute(originalName: "verificationStatus")
        var reconciliationStatus: String = ""

        /// 歸屬的開團名稱清單
        var campaignNames: [String] = []

        /// 收款狀態的原始值
        var paymentReceiptStatus: String = PaymentReceiptStatus.pending.rawValue

        /// 是否以貨到付款方式成立
        var isCashOnDelivery: Bool = false

        /// 訂單照片
        var photos: [Data] = []

        /// 合併來源訂單編號
        var mergedSourceIDs: [String] = []

        /// 費用快照
        var feeEntries: [PersistedFeeEntry] = []

        /// 依原始欄位建立 V18 的影子記錄
        ///
        /// - Parameters:
        ///   - id: 訂單識別碼
        ///   - customer: 客戶資料
        ///   - status: 訂單狀態
        ///   - currency: 商品原始幣別代碼
        ///   - date: 訂單建立或更新日期
        ///   - items: 商品項目
        ///   - itemCost: 商品成本
        ///   - domesticShipping: 國內運費成本
        ///   - internationalShipping: 國際運費成本
        ///   - foreignDomesticShipping: 商品來源國當地國內運費成本
        ///   - cardFeeRate: 刷卡手續費比例
        ///   - platformFeeRate: 平台手續費比例
        ///   - paymentFeeRate: 金流手續費比例
        ///   - chargedAmount: 實際收款金額
        ///   - cardlessDeductionAmount: 無卡付款折抵金額
        ///   - cardlessSupplementAmount: 無卡付款補款金額
        ///   - orderSource: 訂單來源
        ///   - categories: 商品類別清單
        ///   - paymentMethod: 付款方式
        ///   - notes: 訂單備註
        ///   - reconciliationStatus: 對帳狀態
        ///   - campaignNames: 歸屬的開團名稱清單
        ///   - paymentReceiptStatus: 收款狀態的原始值
        ///   - isCashOnDelivery: 是否以貨到付款方式成立
        ///   - photos: 訂單照片
        ///   - mergedSourceIDs: 合併來源訂單編號
        ///   - feeEntries: 費用快照
        init(
            id: String,
            customer: LedgerCustomer,
            status: OrderStatus,
            currency: String,
            date: Date,
            items: [LedgerOrderItem],
            itemCost: Decimal,
            domesticShipping: Decimal,
            internationalShipping: Decimal,
            foreignDomesticShipping: Decimal,
            cardFeeRate: Decimal,
            platformFeeRate: Decimal,
            paymentFeeRate: Decimal,
            chargedAmount: Decimal,
            cardlessDeductionAmount: Decimal,
            cardlessSupplementAmount: Decimal,
            orderSource: String,
            categories: [String],
            paymentMethod: String,
            notes: String,
            reconciliationStatus: String,
            campaignNames: [String],
            paymentReceiptStatus: String,
            isCashOnDelivery: Bool,
            photos: [Data],
            mergedSourceIDs: [String],
            feeEntries: [PersistedFeeEntry]
        ) {
            self.id = id
            self.customer = customer
            self.status = status
            self.currency = currency
            self.date = date
            self.items = items
            self.itemCost = itemCost
            self.domesticShipping = domesticShipping
            self.internationalShipping = internationalShipping
            self.foreignDomesticShipping = foreignDomesticShipping
            self.cardFeeRate = cardFeeRate
            self.platformFeeRate = platformFeeRate
            self.paymentFeeRate = paymentFeeRate
            self.chargedAmount = chargedAmount
            self.cardlessDeductionAmount = cardlessDeductionAmount
            self.cardlessSupplementAmount = cardlessSupplementAmount
            self.orderSource = orderSource
            self.categories = categories
            self.paymentMethod = paymentMethod
            self.notes = notes
            self.reconciliationStatus = reconciliationStatus
            self.campaignNames = campaignNames
            self.paymentReceiptStatus = paymentReceiptStatus
            self.isCashOnDelivery = isCashOnDelivery
            self.photos = photos
            self.mergedSourceIDs = mergedSourceIDs
            self.feeEntries = feeEntries
        }
    }

    /// V18 的付款方式主檔影子；保留貨到付款旗標欄位，只供遷移與回填使用，App 執行期間不讀寫
    @Model
    final class PaymentMethodRecord {

        /// 以付款方式名稱建立索引，供查詢與更新
        #Index<PaymentMethodRecord>([\.name])

        /// 付款方式名稱；同時作為 upsert 識別值
        var name: String

        /// 是否屬於「無卡」類付款方式 (例如「無卡」「無卡存款」)
        var isCardless: Bool = false

        /// 是否屬於「銀行匯款」類付款方式
        var isBankTransfer: Bool = false

        /// 是否屬於「貨到付款」類付款方式
        var isCashOnDelivery: Bool = false

        /// 依原始欄位建立 V18 的付款方式影子記錄
        ///
        /// - Parameters:
        ///   - name: 付款方式名稱
        ///   - isCardless: 是否屬於無卡類付款方式
        ///   - isBankTransfer: 是否屬於銀行匯款類付款方式
        ///   - isCashOnDelivery: 是否屬於貨到付款類付款方式
        init(
            name: String,
            isCardless: Bool = false,
            isBankTransfer: Bool = false,
            isCashOnDelivery: Bool = false
        ) {
            self.name = name
            self.isCardless = isCardless
            self.isBankTransfer = isBankTransfer
            self.isCashOnDelivery = isCashOnDelivery
        }
    }
}

/// V19 schema：移除訂單的三個舊費率與貨到付款旗標，以及付款方式的貨到付款旗標；當前最新版本 (target)
enum BuyLedgerSchemaV19: VersionedSchema {

    // MARK: - Properties

    /// 版本識別
    static var versionIdentifier: Schema.Version {
        Schema.Version(19, 0, 0)
    }

    /// 此版本使用的 SwiftData model，全部引用 top-level 型別
    static var models: [any PersistentModel.Type] {
        [
            OrderRecord.self,
            CategoryRecord.self,
            PaymentMethodRecord.self,
            CurrencyMetadataRecord.self,
            OrderSourceRecord.self,
            ReconciliationStatusRecord.self,
            CampaignRecord.self,
            CampaignReminderRecord.self,
            FeeItemRecord.self,
        ]
    }
}

/// 對帳狀態主檔改名 (V15 → V16) 的跨階段暫存
enum ReconciliationStatusRenameMigration {

    // MARK: - Properties

    /// `willMigrate` 讀出、`didMigrate` 寫回的對帳狀態主檔名稱清單
    nonisolated(unsafe) static var carriedNames: [String] = []
}

/// BuyLedger SwiftData migration plan
enum BuyLedgerMigrationPlan: SchemaMigrationPlan {

    // MARK: - Properties

    /// migration plan 涉及的所有 schema 版本
    static var schemas: [any VersionedSchema.Type] {
        [
            BuyLedgerSchemaV15.self,
            BuyLedgerSchemaV16.self,
            BuyLedgerSchemaV17.self,
            BuyLedgerSchemaV18.self,
            BuyLedgerSchemaV19.self,
        ]
    }

    /// V15→V16 自訂遷移；V16→V17 輕量遷移；V17→V18 自訂遷移 (回填)；V18→V19 自訂遷移 (補完回填並移除舊欄位)
    static var stages: [MigrationStage] {
        [
            .custom(
                fromVersion: BuyLedgerSchemaV15.self,
                toVersion: BuyLedgerSchemaV16.self,
                willMigrate: { context in
                    let records = try context.fetch(
                        FetchDescriptor<BuyLedgerSchemaV15.VerificationStatusRecord>()
                    )
                    ReconciliationStatusRenameMigration.carriedNames = records.map { $0.name }
                },
                didMigrate: { context in
                    for name in ReconciliationStatusRenameMigration.carriedNames {
                        context.insert(ReconciliationStatusRecord(name: name))
                    }
                    try context.save()
                    ReconciliationStatusRenameMigration.carriedNames = []
                }
            ),
            .lightweight(fromVersion: BuyLedgerSchemaV16.self, toVersion: BuyLedgerSchemaV17.self),
            .custom(
                fromVersion: BuyLedgerSchemaV17.self,
                toVersion: BuyLedgerSchemaV18.self,
                willMigrate: nil,
                didMigrate: { context in
                    try FeeBackfillRecords.fillMissing(in: context)
                    try context.save()
                }
            ),
            .custom(
                fromVersion: BuyLedgerSchemaV18.self,
                toVersion: BuyLedgerSchemaV19.self,
                willMigrate: { context in
                    // 成功的回填一定會建立費用項目；完全沒有代表上一個階段的回填沒做完，
                    // 趁舊欄位還讀得到時補上，之後這些欄位就會被移除
                    let feeItemCount = try context.fetchCount(FetchDescriptor<FeeItemRecord>())
                    guard feeItemCount == 0 else {
                        return
                    }
                    try FeeBackfillRecords.fillMissing(in: context)
                    try context.save()
                },
                didMigrate: nil
            ),
        ]
    }
}
