//
//  OrderDetailContent.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 訂單詳情顯示的內容，不含照片
struct OrderDetailContent: Equatable, Sendable {

    // MARK: - Properties

    /// 訂單編號
    let id: LedgerOrder.ID

    /// 顯示用的訂單編號短碼
    let displayID: String

    /// 客戶名稱
    let customerName: String

    /// 訂單狀態
    let status: OrderStatus

    /// 訂單日期
    let date: Date

    /// 交易幣別代碼，商品小計以它顯示
    let currencyCode: String

    /// 訂單來源；空白時為 `nil`
    let orderSource: String?

    /// 有內容的商品類別名稱
    let categories: [String]

    /// 有內容的開團名稱；空陣列代表未歸團
    let campaignNames: [String]

    /// 獲利與收款摘要
    let financials: OrderDetailFinancials

    /// 無卡明細；沒有折抵也沒有補款時為 `nil`
    let cardless: OrderDetailCardless?

    /// 成本拆解；總成本不大於 0 時為 `nil`
    let costBreakdown: OrderDetailCostBreakdown?

    /// 商品明細
    let items: [OrderDetailItem]

    /// 備註原文；沒有內容時為 `nil`
    let notes: String?

    /// 狀態選單的選項
    let statusOptions: [OrderStatus]

    /// 是否提供合併
    let canMerge: Bool
}

// MARK: - Init

extension OrderDetailContent {

    /// 由共用模組的詳情內容建立
    ///
    /// - Parameters:
    ///   - detail: 共用模組的詳情內容
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(_ detail: SharedPresentation.orderdetail.OrderDetailData, reader: SharedFieldReader) {
        self.init(
            id: detail.id,
            displayID: detail.displayId,
            customerName: detail.customerName,
            status: OrderStatus(detail.status),
            date: EpochMilliseconds(detail.dateEpochMillis).date,
            currencyCode: detail.currencyCode,
            orderSource: detail.orderSource,
            categories: detail.categories,
            campaignNames: detail.campaignNames,
            financials: OrderDetailFinancials(detail.financials, reader: reader),
            cardless: detail.cardless.map { OrderDetailCardless($0, reader: reader) },
            costBreakdown: detail.costBreakdown.map {
                OrderDetailCostBreakdown($0, reader: reader)
            },
            items: detail.items.map { OrderDetailItem($0, reader: reader) },
            notes: detail.notes,
            statusOptions: detail.statusOptions.map { OrderStatus($0.status) },
            canMerge: detail.canMerge
        )
    }
}

// MARK: - Computed Properties

extension OrderDetailContent {

    /// 訂單來源的顯示文字，沒有來源時顯示空狀態符號
    var orderSourceText: String {
        orderSource ?? "—"
    }

    /// 商品類別以「、」串接的文字，沒有類別時顯示空狀態符號
    var categoriesText: String {
        categories.isEmpty ? "—" : categories.formatted(.ideographicCommaList(omitsBlank: false))
    }

    /// 開團名稱以「、」串接的文字；未歸團時為 `nil`，畫面改顯示未歸團
    var campaignNamesText: String? {
        campaignNames.isEmpty
            ? nil
            : campaignNames.formatted(.ideographicCommaList(omitsBlank: false))
    }

    #if DEBUG

    /// Preview 使用的固定內容，有兩項商品、備註與一筆費用
    static var sample: OrderDetailContent {
        let totalCost = Decimal(942_538) / 100
        return OrderDetailContent(
            id: "BL-2604-018",
            displayID: "BL-2604-018",
            customerName: "林書宇",
            status: .shipping,
            date: Date(timeIntervalSince1970: 1_777_161_600),
            currencyCode: "KRW",
            orderSource: "蝦皮",
            categories: ["美妝"],
            campaignNames: [],
            financials: OrderDetailFinancials(
                revenue: 11_800,
                totalCost: totalCost,
                fees: Decimal(13_338) / 100,
                profit: Decimal(237_462) / 100,
                isProfitNegative: false,
                margin: Decimal(2_012) / 10_000
            ),
            cardless: nil,
            costBreakdown: OrderDetailCostBreakdown(
                totalCost: totalCost,
                components: [
                    OrderDetailCostComponent(id: "itemCost", kind: .itemCost, amount: 8_892),
                    OrderDetailCostComponent(
                        id: "domesticShipping",
                        kind: .domesticShipping,
                        amount: 80
                    ),
                    OrderDetailCostComponent(
                        id: "internationalShipping",
                        kind: .internationalShipping,
                        amount: 320
                    ),
                    OrderDetailCostComponent(
                        id: "fee-刷卡手續費",
                        kind: .fee(name: "刷卡手續費", index: 0),
                        amount: Decimal(13_338) / 100
                    ),
                ]
            ),
            items: [
                OrderDetailItem(
                    id: "item-1",
                    name: "Tamburins 香水 Chamo 50ml",
                    quantity: 1,
                    subtotal: 95_000
                ),
                OrderDetailItem(
                    id: "item-2",
                    name: "Gentle Monster Her 02",
                    quantity: 1,
                    subtotal: 295_000
                ),
            ],
            notes: "客戶指定到貨後先拍照確認，再安排出貨。",
            statusOptions: OrderStatus.allCases.filter { $0 != .merged },
            canMerge: true
        )
    }

    #endif
}
