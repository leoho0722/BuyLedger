//
//  OrderEditBasicSection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/8.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 訂單的客戶、來源、類別與日期區段
struct OrderEditBasicSection: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 訂購日期說明使用的時區
    @Environment(\.timeZone) private var timeZone

    /// 表單目前顯示的內容
    let editor: OrderEditEditor

    /// 輸入元件的綁定
    let bindings: OrderEditBindings

    /// 把使用者的操作交給訂單表單的共用 Store
    let send: OrderEditStoreFactory.Send

    /// 表單共用的鍵盤焦點綁定
    let focusedField: FocusState<OrderEditViewState.FocusedField?>.Binding

    // MARK: - Body

    /// 組合區段或元件的內容
    var body: some View {
        Section {
            fields
        } header: {
            sectionHeader
        } footer: {
            sectionFooter
        }
    }
}

// MARK: - Private Views

private extension OrderEditBasicSection {

    /// 客戶名稱、來源、類別與訂購日期
    @ViewBuilder
    var fields: some View {
        BLTextField(
            "orders.list.label.customerName",
            text: bindings.customerName,
            focus: focusedField,
            equals: .customerName
        )
        .textContentType(.name)
        .accessibilityIdentifier(BLAccessibilityID.OrderEdit.customerField)

        orderSourcePickerRow

        categoryPickerRow

        orderDateRow
    }

    /// 訂單來源的選擇器入口，保留原有選取值與提示文字
    var orderSourcePickerRow: some View {
        OrderEditSelectionRow(
            title: "orders.detail.label.orderSource",
            identifier: BLAccessibilityID.OrderEdit.sourceRow
        ) {
            send(SharedPresentation.orderedit.OrderEditIntent.PickerOpened(picker: .ORDER_SOURCE))
        } value: {
            Group {
                if editor.form.orderSource.isEmpty {
                    Text("orders.edit.label.selectSource")
                } else {
                    Text(verbatim: editor.form.orderSource)
                }
            }
        }
    }

    /// 商品類別的選擇器入口，保留原有選取值與提示文字
    var categoryPickerRow: some View {
        OrderEditSelectionRow(
            title: "orders.list.label.itemCategory",
            identifier: BLAccessibilityID.OrderEdit.categoryRow,
            valueAlignment: .trailing
        ) {
            send(SharedPresentation.orderedit.OrderEditIntent.PickerOpened(picker: .CATEGORY))
        } value: {
            Group {
                if editor.form.categories.isEmpty {
                    Text("orders.edit.label.selectCategories")
                } else {
                    Text(
                        verbatim: editor.form.categories.formatted(
                            .ideographicCommaList(omitsBlank: false)
                        )
                    )
                }
            }
        }
    }

    /// 以系統精簡日期選擇器編輯日期與時分
    var orderDateRow: some View {
        DatePicker(
            "orders.edit.label.orderDate",
            selection: bindings.date,
            displayedComponents: [.date, .hourAndMinute]
        )
        .datePickerStyle(.compact)
        .environment(\.locale, locale)
        .accessibilityIdentifier(BLAccessibilityID.OrderEdit.orderDatePicker)
    }

    /// 基本資料的區段標題
    var sectionHeader: some View {
        Text("orders.edit.label.basicInformation")
    }

    /// 訂購時間與必填欄位說明
    var sectionFooter: some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing8) {
            Text(editor.orderDateTimestampText(timeZone: timeZone, locale: locale))
                .font(LKFont.footnote)
                .foregroundStyle(LKColor.textSecondary)
                .monospacedDigit()
                .accessibilityIdentifier(BLAccessibilityID.OrderEdit.orderDateTimestamp)

            if !editor.flags.hasRequiredFields {
                Text("orders.edit.message.basicFieldsRequired")
                    .font(LKFont.footnote)
                    .foregroundStyle(LKColor.textSecondary)
            }
        }
    }
}

// MARK: - Preview

#if DEBUG

#Preview {
    @Previewable @FocusState var focusedField: OrderEditViewState.FocusedField?

    let host = OrderEditStoreFactory.Handle(fixed: .sample).host

    Form {
        OrderEditBasicSection(
            editor: .sample,
            bindings: OrderEditBindings(host: host, editor: .sample),
            send: { _ in },
            focusedField: $focusedField
        )
    }
}

#endif
