//
//  SharedContentTestDecoder.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2027/1/2.
//

import BuyLedgerSharedData
import Foundation

@testable import BuyLedger

/// 測試從共用資料庫讀回的內容，由共用模組的型別轉成 App 的型別
struct SharedContentTestDecoder {}

// MARK: - Nested Types

extension SharedContentTestDecoder {

    /// 讀回的內容轉不成 App 的型別
    enum ValueError: Error {

        /// 有讀不懂的值
        ///
        /// - Parameter field: 欄位名稱
        case unreadable(field: String)
    }
}

// MARK: - Internal Method

extension SharedContentTestDecoder {

    /// 轉換訂單，不含照片
    ///
    /// - Parameter order: 共用模組交出的訂單
    /// - Returns: 訂單，照片是空的
    /// - Throws: 有讀不懂的值時丟出 `ValueError.unreadable(field:)`
    func decode(_ order: SharedData.RawOrder) throws -> LedgerOrder {
        LedgerOrder(
            id: order.id,
            customer: LedgerCustomer(
                name: order.customerName,
                initials: order.customerInitials,
                tier: try value(
                    CustomerTier(rawValue: order.customerTier),
                    field: "customerTier"
                )
            ),
            status: try value(OrderStatus(rawValue: order.status), field: "status"),
            currency: CurrencyCode(rawValue: order.currency),
            date: EpochMilliseconds(order.dateEpochMillis).date,
            items: try order.items.map { item in try decode(item) },
            itemCost: try amount(order.itemCost, field: "itemCost"),
            domesticShipping: try amount(order.domesticShipping, field: "domesticShipping"),
            internationalShipping: try amount(
                order.internationalShipping,
                field: "internationalShipping"
            ),
            foreignDomesticShipping: try amount(
                order.foreignDomesticShipping,
                field: "foreignDomesticShipping"
            ),
            chargedAmount: try amount(order.chargedAmount, field: "chargedAmount"),
            cardlessDeductionAmount: try amount(
                order.cardlessDeductionAmount,
                field: "cardlessDeductionAmount"
            ),
            cardlessSupplementAmount: try amount(
                order.cardlessSupplementAmount,
                field: "cardlessSupplementAmount"
            ),
            orderSource: order.orderSource,
            categories: order.categories,
            paymentMethod: order.paymentMethod,
            notes: order.notes,
            reconciliationStatus: order.reconciliationStatus,
            campaignNames: order.campaignNames,
            paymentReceiptStatus: try value(
                PaymentReceiptStatus(rawValue: order.paymentReceiptStatus),
                field: "paymentReceiptStatus"
            ),
            photos: [],
            mergedSourceIDs: order.mergedSourceIds,
            feeEntries: try order.feeEntries.map { entry in
                try decode(entry)
            }
        )
    }

    /// 轉換開團
    ///
    /// - Parameter campaign: 共用模組交出的開團
    /// - Returns: 開團
    /// - Throws: 有讀不懂的值時丟出 `ValueError.unreadable(field:)`
    func decode(_ campaign: SharedData.RawCampaign) throws -> Campaign {
        Campaign(
            id: campaign.id,
            name: campaign.name,
            openDate: EpochMilliseconds(campaign.openDateEpochMillis).date,
            closeDate: campaign.closeDateEpochMillis.map { EpochMilliseconds($0).date },
            status: try value(CampaignStatus(rawValue: campaign.status), field: "status"),
            settledDate: campaign.settledDateEpochMillis.map { EpochMilliseconds($0).date },
            notes: campaign.notes
        )
    }

    /// 轉換付款方式
    ///
    /// - Parameter method: 共用模組交出的付款方式
    /// - Returns: 付款方式
    func decode(_ method: SharedData.RawPaymentMethod) -> PaymentMethodInfo {
        PaymentMethodInfo(
            name: method.name,
            isCardless: method.isCardless,
            isBankTransfer: method.isBankTransfer
        )
    }

    /// 轉換訂單來源
    ///
    /// - Parameter source: 共用模組交出的訂單來源
    /// - Returns: 訂單來源
    /// - Throws: 有讀不懂的值時丟出 `ValueError.unreadable(field:)`
    func decode(_ source: SharedData.RawOrderSource) throws -> OrderSourceInfo {
        OrderSourceInfo(
            name: source.name,
            fees: try decode(source.fees),
            acceptedPaymentMethods: try source.acceptedPaymentMethods.map {
                method in
                AcceptedPaymentMethod(
                    paymentMethodName: method.paymentMethodName,
                    fees: try decode(method.fees)
                )
            }
        )
    }

    /// 轉換費用項目
    ///
    /// - Parameter item: 共用模組交出的費用項目
    /// - Returns: 費用項目
    /// - Throws: 有讀不懂的值時丟出 `ValueError.unreadable(field:)`
    func decode(_ item: SharedData.RawFeeItem) throws -> FeeItemInfo {
        FeeItemInfo(
            name: item.name,
            calculation: try value(
                FeeCalculation(rawValue: item.calculation),
                field: "calculation"
            ),
            rateBase: try value(FeeRateBase(rawValue: item.rateBase), field: "rateBase"),
            rounding: try value(FeeRounding(rawValue: item.rounding), field: "rounding"),
            defaultValue: try amount(item.defaultValue, field: "defaultValue"),
            appliesToNewOrders: item.appliesToNewOrders
        )
    }

    /// 轉換開團的行事曆提醒
    ///
    /// - Parameter link: 共用模組交出的行事曆提醒
    /// - Returns: 行事曆提醒
    func decode(_ link: SharedData.RawReminderLink) -> CampaignReminderLink {
        CampaignReminderLink(
            eventIdentifier: link.eventIdentifier,
            reminderTimestamp: EpochMilliseconds(link.reminderEpochMillis).date
        )
    }
}

// MARK: - Private Method

private extension SharedContentTestDecoder {

    /// 轉換訂單的一個商品
    ///
    /// - Parameter item: 共用模組交出的商品
    /// - Returns: 商品
    /// - Throws: 有讀不懂的值時丟出 `ValueError.unreadable(field:)`
    func decode(_ item: SharedData.RawOrderItem) throws -> LedgerOrderItem {
        LedgerOrderItem(
            id: try value(UUID(uuidString: item.id), field: "items.id"),
            name: item.name,
            quantity: Int(item.quantity),
            unitPrice: try amount(item.unitPrice, field: "items.unitPrice")
        )
    }

    /// 轉換訂單的一筆費用
    ///
    /// - Parameter entry: 共用模組交出的費用
    /// - Returns: 費用
    /// - Throws: 有讀不懂的值時丟出 `ValueError.unreadable(field:)`
    func decode(_ entry: SharedData.RawOrderFeeEntry) throws -> OrderFeeEntry {
        OrderFeeEntry(
            name: entry.name,
            calculation: try value(
                FeeCalculation(rawValue: entry.calculation),
                field: "feeEntries.calculation"
            ),
            rateBase: try value(FeeRateBase(rawValue: entry.rateBase), field: "feeEntries.rateBase"),
            rounding: try value(FeeRounding(rawValue: entry.rounding), field: "feeEntries.rounding"),
            value: try amount(entry.value, field: "feeEntries.value"),
            origin: try value(FeeEntryOrigin(rawValue: entry.origin), field: "feeEntries.origin")
        )
    }

    /// 轉換訂單來源或付款方式設定的費用數值
    ///
    /// - Parameter fees: 共用模組交出的費用數值
    /// - Returns: 費用數值，順序不變
    /// - Throws: 有讀不懂的值時丟出 `ValueError.unreadable(field:)`
    func decode(_ fees: [SharedData.RawFeeValue]) throws -> [FeeItemValue] {
        try fees.map { fee in
            FeeItemValue(
                feeItemName: fee.feeItemName,
                value: try amount(fee.value, field: "fees.value")
            )
        }
    }

    /// 解析金額、費率或比例
    ///
    /// - Parameters:
    ///   - text: 十進位字串
    ///   - field: 欄位名稱
    /// - Returns: 數值
    /// - Throws: 格式不符時丟出 `ValueError.unreadable(field:)`
    func amount(_ text: String, field: String) throws -> Decimal {
        try value(CanonicalDecimal(parsing: text)?.value, field: field)
    }

    /// 取出解析的結果
    ///
    /// - Parameters:
    ///   - parsed: 解析的結果，讀不懂時為 `nil`
    ///   - field: 欄位名稱
    /// - Returns: 解析出的值
    /// - Throws: 讀不懂時丟出 `ValueError.unreadable(field:)`
    func value<Value>(_ parsed: Value?, field: String) throws -> Value {
        guard let parsed else {
            throw ValueError.unreadable(field: field)
        }
        return parsed
    }
}
