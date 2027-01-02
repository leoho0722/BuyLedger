//
//  SharedContentTestConverter.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2027/1/2.
//

import BuyLedgerSharedData
import Foundation

@testable import BuyLedger

/// 測試放進共用資料庫的內容，由 App 的型別轉成共用模組的型別
struct SharedContentTestConverter {}

// MARK: - Internal Method

extension SharedContentTestConverter {

    /// 轉成共用模組的訂單
    ///
    /// - Parameter order: 訂單，照片另外交給共用模組
    /// - Returns: 不含照片的訂單
    func convert(_ order: LedgerOrder) -> SharedData.RawOrder {
        SharedData.RawOrder(
            id: order.id,
            customerName: order.customer.name,
            customerInitials: order.customer.initials,
            customerTier: order.customer.tier.rawValue,
            status: order.status.rawValue,
            currency: order.currency.rawValue,
            dateEpochMillis: EpochMilliseconds(order.date).value,
            items: order.items.map { item in
                SharedData.RawOrderItem(
                    id: item.id.uuidString,
                    name: item.name,
                    quantity: Int32(item.quantity),
                    unitPrice: text(item.unitPrice)
                )
            },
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
            paymentReceiptStatus: order.paymentReceiptStatus.rawValue,
            mergedSourceIds: order.mergedSourceIDs,
            feeEntries: order.feeEntries.map { entry in
                SharedData.RawOrderFeeEntry(
                    name: entry.name,
                    calculation: entry.calculation.rawValue,
                    rateBase: entry.rateBase.rawValue,
                    rounding: entry.rounding.rawValue,
                    value: text(entry.value),
                    origin: entry.origin.rawValue
                )
            }
        )
    }

    /// 轉成共用模組的開團
    ///
    /// - Parameter campaign: 開團
    /// - Returns: 交給共用模組的開團
    func convert(_ campaign: Campaign) -> SharedData.RawCampaign {
        SharedData.RawCampaign(
            id: campaign.id,
            name: campaign.name,
            openDateEpochMillis: EpochMilliseconds(campaign.openDate).value,
            closeDateEpochMillis: campaign.closeDate.map { EpochMilliseconds($0).value },
            status: campaign.status.rawValue,
            settledDateEpochMillis: campaign.settledDate.map { EpochMilliseconds($0).value },
            notes: campaign.notes
        )
    }

    /// 轉成共用模組的付款方式
    ///
    /// - Parameter method: 付款方式與分類
    /// - Returns: 交給共用模組的付款方式
    func convert(_ method: PaymentMethodInfo) -> SharedData.RawPaymentMethod {
        SharedData.RawPaymentMethod(
            name: method.name,
            isCardless: method.isCardless,
            isBankTransfer: method.isBankTransfer
        )
    }

    /// 轉成共用模組的費用項目
    ///
    /// - Parameter item: 費用項目
    /// - Returns: 交給共用模組的費用項目
    func convert(_ item: FeeItemInfo) -> SharedData.RawFeeItem {
        SharedData.RawFeeItem(
            name: item.name,
            calculation: item.calculation.rawValue,
            rateBase: item.rateBase.rawValue,
            rounding: item.rounding.rawValue,
            defaultValue: text(item.defaultValue),
            appliesToNewOrders: item.appliesToNewOrders
        )
    }

    /// 轉成共用模組的訂單來源
    ///
    /// - Parameter source: 訂單來源與它的設定
    /// - Returns: 交給共用模組的訂單來源
    func convert(_ source: OrderSourceInfo) -> SharedData.RawOrderSource {
        SharedData.RawOrderSource(
            name: source.name,
            fees: convert(source.fees),
            acceptedPaymentMethods: source.acceptedPaymentMethods.map { method in
                SharedData.RawAcceptedPaymentMethod(
                    paymentMethodName: method.paymentMethodName,
                    fees: convert(method.fees)
                )
            }
        )
    }
}

// MARK: - Private Method

private extension SharedContentTestConverter {

    /// 轉成共用模組的費用數值
    ///
    /// - Parameter fees: 費用項目的名稱與數值
    /// - Returns: 順序相同的費用數值
    func convert(_ fees: [FeeItemValue]) -> [SharedData.RawFeeValue] {
        fees.map {
            SharedData.RawFeeValue(feeItemName: $0.feeItemName, value: text($0.value))
        }
    }

    /// 轉成共用模組使用的金額寫法
    ///
    /// - Parameter amount: 金額或費率
    /// - Returns: 正規化的十進位字串
    func text(_ amount: Decimal) -> String {
        CanonicalDecimal(amount).text
    }
}
