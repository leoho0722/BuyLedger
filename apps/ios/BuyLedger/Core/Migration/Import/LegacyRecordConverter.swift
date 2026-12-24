//
//  LegacyRecordConverter.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedData
import BuyLedgerSharedMigration
import Foundation

/// 把讀出的紀錄轉換成交給共用模組的型別
struct LegacyRecordConverter {

    // MARK: - Properties

    /// 產生商品項目的識別碼；SwiftData 沒有保存，共用資料庫需要
    let makeItemID: @Sendable () -> UUID
}

// MARK: - Internal Method

extension LegacyRecordConverter {

    /// 轉換付款方式
    ///
    /// - Parameter method: 付款方式
    /// - Returns: 交給共用模組的付款方式
    func convert(_ method: LegacyPaymentMethod) -> SharedData.RawPaymentMethod {
        SharedData.RawPaymentMethod(
            name: method.name,
            isCardless: method.isCardless,
            isBankTransfer: method.isBankTransfer
        )
    }

    /// 轉換訂單來源
    ///
    /// - Parameter source: 訂單來源
    /// - Returns: 交給共用模組的訂單來源
    func convert(_ source: LegacyOrderSource) -> SharedData.RawOrderSource {
        SharedData.RawOrderSource(
            name: source.name,
            fees: source.fees.map { convert($0) },
            acceptedPaymentMethods: source.acceptedPaymentMethods.map { method in
                SharedData.RawAcceptedPaymentMethod(
                    paymentMethodName: method.paymentMethodName,
                    fees: method.fees.map { convert($0) }
                )
            }
        )
    }

    /// 轉換費用項目
    ///
    /// - Parameter item: 費用項目
    /// - Returns: 交給共用模組的費用項目
    func convert(_ item: LegacyFeeItem) -> SharedData.RawFeeItem {
        SharedData.RawFeeItem(
            name: item.name,
            calculation: item.calculation,
            rateBase: item.rateBase,
            rounding: item.rounding,
            defaultValue: text(item.defaultValue),
            appliesToNewOrders: item.appliesToNewOrders
        )
    }

    /// 轉換開團
    ///
    /// - Parameter campaign: 開團
    /// - Returns: 交給共用模組的開團
    func convert(_ campaign: LegacyCampaign) -> SharedData.RawCampaign {
        SharedData.RawCampaign(
            id: campaign.id,
            name: campaign.name,
            openDateEpochMillis: EpochMilliseconds(campaign.openDate).value,
            closeDateEpochMillis: campaign.closeDate.map { EpochMilliseconds($0).value },
            status: campaign.statusRaw,
            settledDateEpochMillis: campaign.settledDate.map { EpochMilliseconds($0).value },
            notes: campaign.notes
        )
    }

    /// 轉換行事曆提醒
    ///
    /// - Parameter link: 行事曆提醒
    /// - Returns: 交給共用模組的行事曆提醒
    func convert(_ link: LegacyReminderLink) -> SharedData.RawReminderLink {
        SharedData.RawReminderLink(
            campaignId: link.campaignID,
            eventIdentifier: link.eventIdentifier,
            reminderEpochMillis: EpochMilliseconds(link.reminderTimestamp).value
        )
    }

    /// 轉換訂單，不含照片
    ///
    /// - Parameter order: 訂單
    /// - Returns: 交給共用模組的訂單
    func convert(_ order: LegacyOrder) -> SharedData.RawOrder {
        SharedData.RawOrder(
            id: order.id,
            customerName: order.customer.name,
            customerInitials: order.customer.initials,
            customerTier: order.customer.tier.rawValue,
            status: order.status.rawValue,
            currency: order.currency,
            dateEpochMillis: EpochMilliseconds(order.date).value,
            items: order.items.map { convert($0) },
            itemCost: text(order.itemCost),
            domesticShipping: text(order.domesticShipping),
            internationalShipping: text(order.internationalShipping),
            foreignDomesticShipping: text(order.foreignDomesticShipping),
            chargedAmount: text(order.chargedAmount),
            cardlessDeductionAmount: text(order.cardlessDeductionAmount),
            cardlessSupplementAmount: text(order.cardlessSupplementAmount),
            orderSource: order.orderSource,
            categories: order.categories,
            paymentMethod: order.paymentMethod,
            notes: order.notes,
            reconciliationStatus: order.reconciliationStatus,
            campaignNames: order.campaignNames,
            paymentReceiptStatus: order.paymentReceiptStatus,
            mergedSourceIds: order.mergedSourceIDs,
            feeEntries: order.feeEntries.map { entry in
                SharedData.RawOrderFeeEntry(
                    name: entry.name,
                    calculation: entry.calculation,
                    rateBase: entry.rateBase,
                    rounding: entry.rounding,
                    value: text(entry.value),
                    origin: entry.origin
                )
            }
        )
    }

    /// 轉換掃描發現的問題
    ///
    /// - Parameter finding: 掃描發現的問題
    /// - Returns: 交給共用模組記錄的問題
    func convert(_ finding: LegacyLedgerFinding) -> SharedMigration.MigrationFinding {
        SharedMigration.MigrationFinding(
            code: finding.code.rawValue,
            entity: finding.entity.rawValue,
            reference: finding.reference,
            detail: finding.field
        )
    }

    /// 轉換資料集的 checksum
    ///
    /// - Parameter report: 對實際交付的內容計算的結果
    /// - Returns: 交給共用模組比對的結果
    func convert(_ report: LedgerDatasetReport) -> SharedMigration.ImportSource {
        SharedMigration.ImportSource(
            checksum: report.checksum,
            entities: report.entities.map { entity in
                SharedMigration.ImportSourceEntity(
                    entity: entity.entity.rawValue,
                    recordCount: Int32(clamping: entity.recordCount),
                    checksum: entity.checksum
                )
            },
            records: report.records.map { record in
                SharedMigration.ImportSourceRecord(
                    entity: record.entity.rawValue,
                    key: record.key,
                    sha256: record.sha256
                )
            }
        )
    }
}

// MARK: - Private Method

private extension LegacyRecordConverter {

    /// 轉換一個費用項目的值
    ///
    /// - Parameter fee: 費用項目的值
    /// - Returns: 交給共用模組的費用項目的值
    func convert(_ fee: PersistedFeeItemValue) -> SharedData.RawFeeValue {
        SharedData.RawFeeValue(feeItemName: fee.feeItemName, value: text(fee.value))
    }

    /// 轉換商品項目
    ///
    /// - Parameter item: 商品項目
    /// - Returns: 交給共用模組的商品項目
    func convert(_ item: LedgerOrderItem) -> SharedData.RawOrderItem {
        SharedData.RawOrderItem(
            id: makeItemID().uuidString,
            name: item.name,
            quantity: Int32(clamping: item.quantity), // 超出範圍時，掃描已經中止匯入
            unitPrice: text(item.unitPrice)
        )
    }

    /// 把金額、費率或比例寫成正規化十進位字串
    ///
    /// - Parameter amount: 數值
    /// - Returns: 正規化十進位字串
    func text(_ amount: Decimal) -> String {
        CanonicalDecimal(amount).text
    }
}
