//
//  OrderEditOptionDraft.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 在選擇器填好、要新增的主檔選項
struct OrderEditOptionDraft: Equatable, Sendable {

    // MARK: - Properties

    /// 主檔種類
    let kind: OrderEditOptionKind

    /// 去除前後空白後的名稱
    let name: String

    /// 是否為無卡付款，只有付款方式使用
    var isCardless = false

    /// 是否為銀行匯款，只有付款方式使用
    var isBankTransfer = false
}

// MARK: - Computed Properties

extension OrderEditOptionDraft {

    /// 送出後仍要留在畫面上的選擇器；付款方式新增後回到清單，其他主檔直接回到表單
    var routeAfterSubmission: OrderEditRoute? {
        switch kind {
        case .paymentMethod:
            .picker(.paymentMethod)

        case .category, .orderSource, .reconciliationStatus:
            nil
        }
    }

    /// 依序交給共用 Store 的意圖
    ///
    /// 名稱在選擇器裡輸入完才送出，所以開啟、填寫與送出一次做完
    var submissionIntents: [any SharedPresentation.orderedit.OrderEditIntent] {
        var intents: [any SharedPresentation.orderedit.OrderEditIntent] = [
            SharedPresentation.orderedit.OrderEditIntent.PickerDismissed.shared,
            SharedPresentation.orderedit.OrderEditIntent.AddOptionTapped(kind: kind.sharedKind),
            SharedPresentation.orderedit.OrderEditIntent.AddOptionNameChanged(name: name),
        ]
        if kind == .paymentMethod {
            intents += [
                SharedPresentation.orderedit.OrderEditIntent.AddOptionCardlessChanged(
                    isCardless: isCardless
                ),
                SharedPresentation.orderedit.OrderEditIntent.AddOptionBankTransferChanged(
                    isBankTransfer: isBankTransfer
                ),
            ]
        }
        intents.append(SharedPresentation.orderedit.OrderEditIntent.AddOptionSubmitted.shared)
        return intents
    }
}
