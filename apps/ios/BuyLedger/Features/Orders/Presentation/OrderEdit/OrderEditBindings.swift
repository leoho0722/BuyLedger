//
//  OrderEditBindings.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation
import SwiftUI

/// 訂單編輯表單輸入元件的綁定；讀的是宿主目前的值，寫入時送出意圖
@MainActor
struct OrderEditBindings {

    // MARK: - Properties

    /// 訂單編輯表單共用 Store 的宿主
    let host: OrderEditStoreFactory.Host

    /// 畫面目前顯示的內容；宿主已經沒有內容而畫面還沒移除時沿用它
    let editor: OrderEditEditor

    /// 畫面目前顯示的新增內容；新增已經結束而頁面還在返回時沿用它
    var addOption: OrderEditAddOption?
}

// MARK: - Computed Properties

extension OrderEditBindings {

    /// 客戶名稱的綁定
    var customerName: Binding<String> {
        host.binding(
            { [editor] in ($0.editor ?? editor).form.customerName },
            send: { SharedPresentation.orderedit.OrderEditIntent.CustomerNameChanged(name: $0) }
        )
    }

    /// 訂購日期的綁定；秒數由共用模組補上
    var date: Binding<Date> {
        host.binding(
            { [editor] in ($0.editor ?? editor).form.date },
            send: {
                SharedPresentation.orderedit.OrderEditIntent.DateChanged(
                    epochMillis: EpochMilliseconds($0).value
                )
            }
        )
    }

    /// 訂單狀態的綁定
    var status: Binding<OrderStatus> {
        host.binding(
            { [editor] in ($0.editor ?? editor).form.status },
            send: {
                SharedPresentation.orderedit.OrderEditIntent.StatusSelected(
                    status: $0.sharedOrderStatus
                )
            }
        )
    }

    /// 單選開團的綁定，空字串代表未歸團
    var campaignName: Binding<String> {
        host.binding(
            { [editor] in ($0.editor ?? editor).form.campaignNames.first ?? "" },
            send: { SharedPresentation.orderedit.OrderEditIntent.CampaignSelected(name: $0) }
        )
    }

    /// 收款狀態的綁定
    var paymentReceiptStatus: Binding<PaymentReceiptStatus> {
        host.binding(
            { [editor] in ($0.editor ?? editor).form.paymentReceiptStatus },
            send: {
                SharedPresentation.orderedit.OrderEditIntent.ReceiptStatusSelected(
                    status: $0.sharedPaymentReceiptStatus
                )
            }
        )
    }

    /// 備註的綁定
    var notes: Binding<String> {
        host.binding(
            { [editor] in ($0.editor ?? editor).form.notes },
            send: { SharedPresentation.orderedit.OrderEditIntent.NotesChanged(notes: $0) }
        )
    }

    /// 新增中選項名稱的綁定
    var addOptionName: Binding<String> {
        host.binding(
            { [addOption] in ($0.addOption ?? addOption)?.name ?? "" },
            send: { SharedPresentation.orderedit.OrderEditIntent.AddOptionNameChanged(name: $0) }
        )
    }

    /// 新增中付款方式無卡標記的綁定
    var addOptionIsCardless: Binding<Bool> {
        host.binding(
            { [addOption] in ($0.addOption ?? addOption)?.isCardless ?? false },
            send: {
                SharedPresentation.orderedit.OrderEditIntent.AddOptionCardlessChanged(
                    isCardless: $0
                )
            }
        )
    }

    /// 新增中付款方式銀行匯款標記的綁定
    var addOptionIsBankTransfer: Binding<Bool> {
        host.binding(
            { [addOption] in ($0.addOption ?? addOption)?.isBankTransfer ?? false },
            send: {
                SharedPresentation.orderedit.OrderEditIntent.AddOptionBankTransferChanged(
                    isBankTransfer: $0
                )
            }
        )
    }

    /// 新增選項名稱欄是否持有焦點的綁定，給只收 `Bool` 的付款方式表單使用
    var isAddOptionNameFocused: Binding<Bool> {
        Binding {
            host.focusedField == .newOptionName
        } set: { isFocused in
            if isFocused {
                host.focusedField = .newOptionName
            } else if host.focusedField == .newOptionName {
                host.focusedField = nil
            }
        }
    }
}

// MARK: - Internal Method

extension OrderEditBindings {

    /// 數字欄位的綁定
    ///
    /// - Parameter field: 要綁定的輸入欄
    /// - Returns: 讀宿主目前值的綁定；不是數字欄位或數值讀不懂時為 `nil`，不提供編輯
    func number(for field: OrderEditViewState.FocusedField) -> Binding<Decimal>? {
        guard let displayedValue = editor.value(of: field) else {
            return nil
        }
        return Binding {
            // 輸入欄移除之前數值才消失時，維持最後讀得懂的數值，不當成 0
            host.viewState.editor?.value(of: field) ?? displayedValue
        } set: { newValue in
            guard let intent = field.changeIntent(value: newValue) else {
                return
            }
            host.send(intent)
        }
    }

    /// 商品名稱的綁定
    ///
    /// - Parameter item: 要編輯的商品明細
    /// - Returns: 讀宿主目前值的綁定
    func name(of item: OrderEditItem) -> Binding<String> {
        host.binding(
            { viewState in
                viewState.editor?.form.items.first { $0.id == item.id }?.name ?? item.name
            },
            send: {
                SharedPresentation.orderedit.OrderEditIntent.ItemNameChanged(
                    itemId: item.id,
                    name: $0
                )
            }
        )
    }

    /// 商品數量的綁定
    ///
    /// - Parameter item: 要編輯的商品明細
    /// - Returns: 讀宿主目前值的綁定；數量讀不懂時為 `nil`，不提供編輯
    func quantity(of item: OrderEditItem) -> Binding<Int>? {
        guard let displayedQuantity = item.quantity else {
            return nil
        }
        return host.binding(
            { viewState in
                let current = viewState.editor?.form.items.first { $0.id == item.id }
                return current?.quantity ?? displayedQuantity
            },
            send: {
                SharedPresentation.orderedit.OrderEditIntent.ItemQuantityChanged(
                    itemId: item.id,
                    text: String($0)
                )
            }
        )
    }
}
