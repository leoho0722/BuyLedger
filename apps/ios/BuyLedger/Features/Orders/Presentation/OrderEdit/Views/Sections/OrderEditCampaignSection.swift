//
//  OrderEditCampaignSection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/8.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 訂單歸團與收款狀態區段
struct OrderEditCampaignSection: View {

    // MARK: - Properties

    /// 表單目前顯示的內容
    let editor: OrderEditEditor

    /// 輸入元件的綁定
    let bindings: OrderEditBindings

    /// 把使用者的操作交給訂單表單的共用 Store
    let send: OrderEditStoreFactory.Send

    // MARK: - Body

    /// 組合區段或元件的內容
    var body: some View {
        Section("orders.edit.label.campaignsPayments") {
            fields
        }
    }
}

// MARK: - Private Views

private extension OrderEditCampaignSection {

    /// 單選或多選開團入口與系統分段收款選單
    @ViewBuilder
    var fields: some View {
        if editor.flags.isMergeContext {
            // 合併情境由選擇列推入開團多選畫面
            campaignPickerRow
        } else {
            Picker("orders.detail.title.campaigns", selection: bindings.campaignName) {
                Text("orders.detail.label.unassigned")
                    .tag("")

                ForEach(editor.options.campaigns, id: \.self) {
                    Text($0)
                        .tag($0)
                }
            }
        }

        Picker("orders.edit.label.paymentStatus", selection: bindings.paymentReceiptStatus) {
            ForEach(PaymentReceiptStatus.allCases) {
                Text($0.title)
                    .tag($0)
            }
        }
        .pickerStyle(.segmented)
    }

    /// 開團的選擇器入口，保留原有選取值與提示文字
    var campaignPickerRow: some View {
        OrderEditSelectionRow(
            title: "orders.detail.title.campaigns",
            identifier: BLAccessibilityID.OrderEdit.campaignRow,
            valueAlignment: .trailing
        ) {
            send(SharedPresentation.orderedit.OrderEditIntent.PickerOpened(picker: .CAMPAIGN))
        } value: {
            campaignsValue
        }
    }

    /// 開團列的值：未歸團走本地化，已選開團名稱以 verbatim 顯示
    @ViewBuilder
    var campaignsValue: some View {
        switch editor.campaignsDisplayText {
        case .unassigned:
            Text("orders.detail.label.unassigned")

        case .names(let text):
            Text(verbatim: text)
        }
    }
}

// MARK: - Preview

#if DEBUG

#Preview {
    let host = OrderEditStoreFactory.Handle(fixed: .sample).host

    Form {
        OrderEditCampaignSection(
            editor: .sample,
            bindings: OrderEditBindings(host: host, editor: .sample),
            send: { _ in }
        )
    }
}

#endif
