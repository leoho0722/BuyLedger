//
//  BLUITestSeedData.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/7/24.
//

import Foundation
import SwiftData

#if DEBUG

/// 將指定組合的 UI 測試資料插入呼叫端提供的 context
struct BLUITestSeedData {

    // MARK: - Properties

    /// 商品類別主檔名稱 (4 筆)
    private static let categoryNames = ["美妝", "服飾", "精品", "生活雜貨"]

    /// 訂單來源主檔名稱 (4 筆)
    private let orderSourceNames = ["蝦皮", "Instagram", "官方網站", "代購社團"]

    /// 本次種子寫入使用的 context
    private let context: ModelContext

    // MARK: - Init

    /// 建立使用指定 context 的種子寫入器
    ///
    /// - Parameter context: 由呼叫端建立並負責儲存的 context
    init(context: ModelContext) {
        self.context = context
    }
}

// MARK: - Internal Method

extension BLUITestSeedData {

    /// 把指定 `profile` 的種子資料插入 context，由呼叫端儲存
    ///
    /// - Parameters:
    ///   - profile: 要寫入的資料組合
    ///   - referenceDate: 推導所有日期的基準時間點
    func seed(_ profile: BLUITestSeedProfile, referenceDate: Date) {
        switch profile {
        case .empty:
            break

        case .lookupsOnly:
            insertLookups()

        case .minimalOrders:
            insertLookups()
            insertOrders(BLUITestSeedOrders().makeMinimalOrders(referenceDate: referenceDate))

        case .fullOrders:
            insertLookups()
            insertOrders(BLUITestSeedOrders().makeFullOrders(referenceDate: referenceDate))

        case .paymentMethodCorrection:
            insertLookups()
            insertOrders(
                BLUITestSeedOrders().makePaymentMethodCorrectionOrders(referenceDate: referenceDate)
            )

        case .revenueAttribution:
            insertLookups()
            let data = BLUITestSeedCampaigns()
            let campaigns = data.makeRevenueAttributionCampaigns(referenceDate: referenceDate)
            insertCampaigns(campaigns)
            insertOrders(
                data.makeRevenueAttributionOrders(
                    referenceDate: referenceDate,
                    campaigns: campaigns
                )
            )

        case .campaignsWithOrders:
            insertLookups()
            let data = BLUITestSeedCampaigns()
            let campaigns = data.makeCampaigns(referenceDate: referenceDate)
            insertCampaigns(campaigns)
            insertOrders(
                data.makeCampaignOrders(referenceDate: referenceDate, campaigns: campaigns)
            )

        case .mergeCandidates:
            insertLookups()
            insertOrders(
                BLUITestSeedOrders().makeMergeCandidateOrders(referenceDate: referenceDate)
            )

        case .photos:
            insertLookups()
            insertOrders(BLUITestSeedOrders().makePhotoOrders(referenceDate: referenceDate))

        case .customerRanking:
            insertLookups()
            insertOrders(
                BLUITestSeedAnalytics().makeCustomerRankingOrders(referenceDate: referenceDate)
            )

        case .insightsRange:
            insertLookups()
            insertOrders(
                BLUITestSeedAnalytics().makeInsightsRangeOrders(
                    referenceDate: referenceDate,
                    orderSourceNames: orderSourceNames,
                    categoryNames: Self.categoryNames
                )
            )

        case .categoryFilter:
            let data = BLUITestSeedCategoryFilter()
            insertLookups(categoryNames: Self.categoryNames + data.additionalCategoryNames)
            insertCampaigns(data.makeCampaigns(referenceDate: referenceDate))
            insertOrders(data.makeOrders(referenceDate: referenceDate))

        case .categoryFilterLarge:
            let data = BLUITestSeedLargeCategoryFilter()
            insertLookups(categoryNames: data.categoryNames, paymentMethods: data.paymentMethods)
            insertCampaigns(data.makeCampaigns(referenceDate: referenceDate))
            insertOrders(data.makeOrders(referenceDate: referenceDate))
        }
    }
}

// MARK: - Private Method

private extension BLUITestSeedData {

    /// 使用基本六種付款方式寫入主檔
    ///
    /// - Parameter categoryNames: 要寫入的商品類別，預設為基本四類
    func insertLookups(categoryNames: [String] = BLUITestSeedData.categoryNames) {
        let defaultPaymentMethods: [PaymentMethodInfo] = [
            PaymentMethodInfo(name: "信用卡", flags: .none),
            PaymentMethodInfo(
                name: "銀行轉帳",
                flags: PaymentMethodFlags(
                    isCardless: false,
                    isBankTransfer: true,
                    isCashOnDelivery: false
                )
            ),
            PaymentMethodInfo(
                name: "無卡",
                flags: PaymentMethodFlags(
                    isCardless: true,
                    isBankTransfer: false,
                    isCashOnDelivery: false
                )
            ),
            PaymentMethodInfo(
                name: "貨到付款",
                flags: PaymentMethodFlags(
                    isCardless: false,
                    isBankTransfer: false,
                    isCashOnDelivery: true
                )
            ),
            PaymentMethodInfo(name: "LINE Pay", flags: .none),
            PaymentMethodInfo(name: "Apple Pay", flags: .none),
        ]

        insertLookups(categoryNames: categoryNames, paymentMethods: defaultPaymentMethods)
    }

    /// 寫入主檔：訂單來源 (含費用設定)、商品類別、付款方式、對帳狀態與費用項目
    ///
    /// - Parameters:
    ///   - categoryNames: 要寫入的商品類別
    ///   - paymentMethods: 要寫入的付款方式
    func insertLookups(categoryNames: [String], paymentMethods: [PaymentMethodInfo]) {
        let paymentMethodNames = paymentMethods.map(\.name)
        for name in orderSourceNames {
            let record = OrderSourceRecord(name: name)
            applyFeeConfiguration(to: record, paymentMethodNames: paymentMethodNames)
            context.insert(record)
        }

        for name in categoryNames {
            context.insert(CategoryRecord(name: name))
        }

        for method in paymentMethods {
            let record = PaymentMethodRecord(name: method.name)
            record.flags = method.currentFlags
            context.insert(record)
        }

        let reconciliationStatusNames = ["待對帳", "對帳成功", "對帳失敗"]
        for name in reconciliationStatusNames {
            context.insert(ReconciliationStatusRecord(name: name))
        }

        insertFeeItems()
    }

    /// 把種子的費用設定寫進訂單來源記錄，沒有設定的訂單來源維持空設定
    ///
    /// - Parameters:
    ///   - record: 要設定的訂單來源記錄
    ///   - paymentMethodNames: 這次寫入主檔的付款方式名稱
    /// - Note: 蝦皮接受信用卡，主檔沒有信用卡時改接受付款方式清單的第一個，費用不變
    /// - Note: 官方網站與 Instagram 接受的付款方式不在主檔時略過該項，避免寫出編輯表單無法選取的接受清單
    func applyFeeConfiguration(to record: OrderSourceRecord, paymentMethodNames: [String]) {
        switch record.name {
        case "蝦皮":
            let acceptedName = paymentMethodNames.contains("信用卡") ? "信用卡" : paymentMethodNames.first
            record.fees = [PersistedFeeItemValue(feeItemName: "平台手續費", value: 0.05)]
            record.acceptedPaymentMethods = acceptedName.map {
                [
                    PersistedAcceptedPaymentMethod(
                        paymentMethodName: $0,
                        fees: [PersistedFeeItemValue(feeItemName: "金流手續費", value: 0.02)]
                    ),
                ]
            } ?? []

        case "官方網站":
            record.acceptedPaymentMethods = [
                PersistedAcceptedPaymentMethod(
                    paymentMethodName: "信用卡",
                    fees: [PersistedFeeItemValue(feeItemName: "金流手續費", value: 0.0275)]
                ),
            ].filter { paymentMethodNames.contains($0.paymentMethodName) }

        case "Instagram":
            record.acceptedPaymentMethods = [
                PersistedAcceptedPaymentMethod(paymentMethodName: "銀行轉帳", fees: []),
            ].filter { paymentMethodNames.contains($0.paymentMethodName) }

        default:
            break
        }
    }

    /// 寫入費用項目主檔
    func insertFeeItems() {
        let feeItems: [FeeItemInfo] = [
            FeeItemInfo(
                name: "刷卡手續費",
                calculation: .rate,
                rateBase: .foreignCardPayment,
                rounding: .unrounded,
                defaultValue: 0.015,
                appliesToNewOrders: true
            ),
            FeeItemInfo(
                name: "平台手續費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .roundUp,
                defaultValue: 0,
                appliesToNewOrders: false
            ),
            FeeItemInfo(
                name: "金流手續費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                defaultValue: 0,
                appliesToNewOrders: false
            ),
            FeeItemInfo(
                name: "包材費",
                calculation: .fixedAmount,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                defaultValue: 30,
                appliesToNewOrders: false
            ),
        ]
        for item in feeItems {
            context.insert(
                FeeItemRecord(
                    name: item.name,
                    calculation: item.calculation.rawValue,
                    rateBase: item.rateBase.rawValue,
                    rounding: item.rounding.rawValue,
                    defaultValue: item.defaultValue,
                    appliesToNewOrders: item.appliesToNewOrders
                )
            )
        }
    }

    /// 把領域訂單逐筆轉成持久化記錄寫入
    ///
    /// - Parameter orders: 要寫入的訂單
    func insertOrders(_ orders: [LedgerOrder]) {
        for order in orders {
            context.insert(OrderRecord(order: order))
        }
    }

    /// 把指定開團逐筆轉成持久化記錄寫入
    ///
    /// - Parameter campaigns: 要寫入的開團
    func insertCampaigns(_ campaigns: [Campaign]) {
        for campaign in campaigns {
            context.insert(CampaignRecord(campaign: campaign))
        }
    }
}

#endif
