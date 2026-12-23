//
//  ParityDataset.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation
import SwiftData

@testable import BuyLedger

/// 對照檔內的整個帳本；各清單的順序就是寫入資料庫的順序
struct ParityDataset: Codable, Sendable {

    // MARK: - Properties

    /// 商品類別的名稱
    var categories: [String] = []

    /// 付款方式
    var paymentMethods: [PaymentMethod] = []

    /// 訂單來源
    var orderSources: [OrderSource] = []

    /// 對帳狀態的名稱
    var reconciliationStatuses: [String] = []

    /// 費用項目
    var feeItems: [FeeItem] = []

    /// 開團
    var campaigns: [ParityCampaign] = []

    /// 開團的行事曆提醒
    var reminderLinks: [ReminderLink] = []

    /// 訂單
    var orders: [ParityOrder] = []
}

// MARK: - Nested Types

extension ParityDataset {

    /// 對照檔內的付款方式
    struct PaymentMethod: Codable, Sendable {

        /// 付款方式名稱
        var name: String

        /// 是否屬於無卡付款
        var isCardless = false

        /// 是否屬於銀行匯款
        var isBankTransfer = false
    }

    /// 對照檔內的一個費用項目值
    struct FeeValue: Codable, Sendable {

        /// 費用項目名稱
        var feeItemName: String

        /// 比例或固定金額的值
        var value: CanonicalDecimal
    }

    /// 對照檔內訂單來源接受的付款方式
    struct AcceptedPaymentMethod: Codable, Sendable {

        /// 付款方式名稱
        var paymentMethodName: String

        /// 搭配這個付款方式時的費用
        var fees: [FeeValue] = []
    }

    /// 對照檔內的訂單來源
    struct OrderSource: Codable, Sendable {

        /// 訂單來源名稱
        var name: String

        /// 訂單來源的費用
        var fees: [FeeValue] = []

        /// 接受的付款方式
        var acceptedPaymentMethods: [AcceptedPaymentMethod] = []
    }

    /// 對照檔內的費用項目
    struct FeeItem: Codable, Sendable {

        /// 費用項目名稱
        var name: String

        /// 計算方式
        var calculation = FeeCalculation.rate

        /// 比例基準
        var rateBase = FeeRateBase.chargedAmount

        /// 尾數處理方式
        var rounding = FeeRounding.roundHalfUp

        /// 帶入新訂單的預設值
        var defaultValue: CanonicalDecimal = "0.05"

        /// 新訂單是否自動帶入
        var appliesToNewOrders = true
    }

    /// 對照檔內的行事曆提醒
    struct ReminderLink: Codable, Sendable {

        /// 開團識別碼
        var campaignID: String

        /// 行事曆事件的識別碼
        var eventIdentifier: String

        /// 提醒時間
        var reminderTimestampEpochMillis: EpochMilliseconds
    }
}

// MARK: - Internal Method

extension ParityDataset {

    /// 建立記憶體資料庫，依清單的順序寫入全部內容
    ///
    /// - Returns: 已儲存全部內容的資料庫
    /// - Throws: 儲存失敗時拋出錯誤
    func makeContainer() throws -> ModelContainer {
        let container = TestContainerCreationLock.withLock {
            PersistenceContainer.makeInMemory(for: .testing)
        }
        let context = ModelContext(container)
        insertLookups(into: context)
        for campaign in campaigns {
            context.insert(CampaignRecord(campaign: campaign.campaign))
        }
        for link in reminderLinks {
            context.insert(
                CampaignReminderRecord(
                    campaignID: link.campaignID,
                    eventIdentifier: link.eventIdentifier,
                    reminderTimestamp: link.reminderTimestampEpochMillis.date
                )
            )
        }
        for order in orders {
            context.insert(OrderRecord(order: order.ledgerOrder))
        }
        try context.save()
        return container
    }
}

// MARK: - Private Method

private extension ParityDataset {

    /// 寫入五種主檔
    ///
    /// - Parameter context: 寫入用的 context
    func insertLookups(into context: ModelContext) {
        for name in categories {
            context.insert(CategoryRecord(name: name))
        }
        for method in paymentMethods {
            context.insert(
                PaymentMethodRecord(
                    name: method.name,
                    isCardless: method.isCardless,
                    isBankTransfer: method.isBankTransfer
                )
            )
        }
        for source in orderSources {
            let record = OrderSourceRecord(name: source.name)
            record.fees = persistedFees(source.fees)
            record.acceptedPaymentMethods = source.acceptedPaymentMethods.map {
                PersistedAcceptedPaymentMethod(
                    paymentMethodName: $0.paymentMethodName,
                    fees: persistedFees($0.fees)
                )
            }
            context.insert(record)
        }
        for name in reconciliationStatuses {
            context.insert(ReconciliationStatusRecord(name: name))
        }
        for item in feeItems {
            context.insert(
                FeeItemRecord(
                    name: item.name,
                    calculation: item.calculation.rawValue,
                    rateBase: item.rateBase.rawValue,
                    rounding: item.rounding.rawValue,
                    defaultValue: item.defaultValue.value,
                    appliesToNewOrders: item.appliesToNewOrders
                )
            )
        }
    }

    /// 轉成資料庫內的費用
    ///
    /// - Parameter fees: 對照檔內的費用
    /// - Returns: 資料庫內的費用
    func persistedFees(_ fees: [FeeValue]) -> [PersistedFeeItemValue] {
        fees.map { PersistedFeeItemValue(feeItemName: $0.feeItemName, value: $0.value.value) }
    }
}
