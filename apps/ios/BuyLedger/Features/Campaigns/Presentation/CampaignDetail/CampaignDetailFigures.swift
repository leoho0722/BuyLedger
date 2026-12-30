//
//  CampaignDetailFigures.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 開團詳情由歸屬訂單算出的結算與分貨
struct CampaignDetailFigures: Equatable, Sendable {

    // MARK: - Properties

    /// 所有歸屬訂單的結算
    let settlement: CampaignSettlement

    /// 可見的客戶分貨列，只看未收款時不含已全部收款的客戶
    let distribution: [CampaignDistributionItem]
}

// MARK: - Init

extension CampaignDetailFigures {

    /// 由共用模組的結算與分貨建立
    ///
    /// - Parameters:
    ///   - figures: 共用模組的結算與分貨
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(_ figures: SharedPresentation.campaigns.CampaignDetailFigures, reader: SharedFieldReader) {
        self.init(
            settlement: CampaignSettlement(figures.settlement, reader: reader),
            distribution: figures.distribution.map {
                CampaignDistributionItem($0, reader: reader)
            }
        )
    }
}

// MARK: - Computed Properties

#if DEBUG

extension CampaignDetailFigures {

    /// Preview 使用的固定內容，一位客戶已收款、一位待收款
    static var sample: CampaignDetailFigures {
        CampaignDetailFigures(
            settlement: CampaignSettlement(
                receivables: 16_780,
                receivedAmount: 11_800,
                outstandingAmount: 4_980,
                receivedRatio: 0.7,
                totalCost: 13_425,
                profit: 3_355,
                margin: Decimal(2) / 10,
                arrivedCount: 1,
                expectedArrivalCount: 2,
                arrivalRatio: 0.5
            ),
            distribution: [
                CampaignDistributionItem(
                    customerName: "林書宇",
                    totalQuantity: 2,
                    totalAmount: 11_800,
                    isFullyReceived: true,
                    orders: [
                        CampaignOrderItem(
                            id: "BL-2604-018",
                            displayID: "BL-2604-018",
                            itemSummary: "Tamburins 香水 Chamo 50ml x1\nGentle Monster Her 02 x1",
                            chargedAmount: 11_800,
                            receiptStatus: .received
                        ),
                    ]
                ),
                CampaignDistributionItem(
                    customerName: "陳美惠",
                    totalQuantity: 1,
                    totalAmount: 4_980,
                    isFullyReceived: false,
                    orders: [
                        CampaignOrderItem(
                            id: "BL-2604-017",
                            displayID: "BL-2604-017",
                            itemSummary: "Matin Kim 羊毛針織外套 x1",
                            chargedAmount: 4_980,
                            receiptStatus: .pending
                        ),
                    ]
                ),
            ]
        )
    }
}

#endif
