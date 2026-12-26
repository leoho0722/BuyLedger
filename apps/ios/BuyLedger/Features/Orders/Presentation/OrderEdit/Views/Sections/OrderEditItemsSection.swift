//
//  OrderEditItemsSection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/8.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 可新增、編輯與刪除商品明細的區段
struct OrderEditItemsSection: View {

    // MARK: - Properties

    /// 目前的動態字級，用來在輔助字級堆疊步進器與單價
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// 非輔助字級時單價輸入欄的寬度，隨 Dynamic Type 縮放
    @ScaledMetric private var unitPriceWidth: CGFloat = 120

    /// 表單目前顯示的內容
    let editor: OrderEditEditor

    /// 輸入元件的綁定
    let bindings: OrderEditBindings

    /// 把使用者的操作交給訂單表單的共用 Store
    let send: OrderEditStoreFactory.Send

    /// 表單共用的鍵盤焦點綁定
    let focusedField: FocusState<OrderEditViewState.FocusedField?>.Binding

    // MARK: - Body

    /// 商品明細區段，內容為可編輯的商品列與新增商品按鈕，標題與頁尾分別顯示幣別與提示
    var body: some View {
        Section {
            itemRows
        } header: {
            sectionHeader
        } footer: {
            sectionFooter
        }
    }
}

// MARK: - Private Views

private extension OrderEditItemsSection {

    /// 商品編輯列、左滑刪除與新增商品入口
    @ViewBuilder
    var itemRows: some View {
        ForEach(editor.form.items) { item in
            itemEditorRow(item: item)
        }
        .onDelete { offsets in
            send(
                SharedPresentation.orderedit.OrderEditIntent.ItemsDeleted(
                    itemIds: editor.form.itemIDs(at: offsets)
                )
            )
        }

        Button {
            send(SharedPresentation.orderedit.OrderEditIntent.ItemAddRequested.shared)
        } label: {
            Label("orders.edit.label.addItem", systemImage: "plus.circle.fill")
        }
    }

    /// 顯示商品名稱、數量與單價的編輯列
    ///
    /// - Parameter item: 要編輯的商品明細
    /// - Returns: 商品名稱輸入框，加上數量步進器與單價輸入的編輯列
    func itemEditorRow(item: OrderEditItem) -> some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing8) {
            // 關閉內容類型，避免系統提供不相關建議
            BLTextField(
                "orders.list.label.itemName",
                text: bindings.name(of: item),
                axis: .vertical,
                focus: focusedField,
                equals: .itemName(id: item.id)
            )
            .lineLimit(1...3)
            .font(LKFont.body.weight(.medium))
            .textContentType(nil)
            .accessibilityIdentifier(BLAccessibilityID.OrderEdit.itemNameField)

            itemControlsLayout {
                quantityControl(item: item)

                Spacer()

                HStack(spacing: LKSpacing.spacing4) {
                    Text("orders.edit.label.unitPrice")
                        .font(LKFont.footnote)
                        .foregroundStyle(LKColor.textSecondary)

                    unitPriceContent(item: item)
                }
            }
            // 輔助字級下採用理想高度，避免 Spacer 在垂直排列中撐出多餘空白
            .fixedSize(horizontal: false, vertical: dynamicTypeSize.isAccessibilitySize)
        }
    }

    /// 數量步進器；數量讀不懂時改為不能編輯的「—」
    ///
    /// - Parameter item: 要編輯的商品明細
    /// - Returns: 帶有目前數量的步進器
    @ViewBuilder
    func quantityControl(item: OrderEditItem) -> some View {
        if let quantity = bindings.quantity(of: item), let quantityText = item.quantityText {
            Stepper(value: quantity, in: 1...999) {
                Text(quantityText)
                    .font(LKFont.footnote)
                    .foregroundStyle(LKColor.textSecondary)
            }
        } else {
            OrderEditUnreadableValue(label: Text("orders.edit.label.quantity"))
        }
    }

    /// 單價輸入欄；單價讀不懂時改為不能編輯的「—」
    ///
    /// - Parameter item: 要編輯的商品明細
    /// - Returns: 整數單價的輸入欄
    @ViewBuilder
    func unitPriceContent(item: OrderEditItem) -> some View {
        if let unitPrice = bindings.number(for: .itemUnitPrice(id: item.id)) {
            BLNumberField(
                value: unitPrice,
                format: .number.precision(.fractionLength(0)).grouping(.never),
                focus: focusedField,
                equals: .itemUnitPrice(id: item.id)
            )
            .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : unitPriceWidth)
            .frame(minHeight: LKSize.tapMinIos)
            .multilineTextAlignment(.trailing)
            .monospacedDigit()
            .labelsHidden()
            .keyboardType(.numberPad)
            .contentShape(.rect)
            .accessibilityIdentifier(BLAccessibilityID.OrderEdit.itemUnitPriceField)
        } else {
            OrderEditUnreadableValue(label: Text("orders.edit.label.unitPrice"))
        }
    }

    /// 商品明細標題與系統清單編輯入口
    var sectionHeader: some View {
        HStack {
            Text(editor.itemDetailsTitle)

            Spacer()

            // 保留左滑刪除，也提供不依賴手勢的系統清單編輯模式入口
            // 與下方可見的「新增商品」形成對稱
            if !editor.form.items.isEmpty {
                EditButton()
                    .font(LKFont.footnote)
                    .textCase(nil)
            }
        }
    }

    /// 空明細提示與成本幣別說明
    @ViewBuilder
    var sectionFooter: some View {
        if editor.form.items.isEmpty {
            Text("orders.edit.message.thereItemsYet")
                .font(LKFont.footnote)
                .foregroundStyle(LKColor.textSecondary)
        } else {
            Text("orders.edit.message.itemPricesRecorded")
                .font(LKFont.footnote)
                .foregroundStyle(LKColor.textSecondary)
        }
    }
}

// MARK: - Private Method

private extension OrderEditItemsSection {

    /// 數量步進器與單價輸入依動態字級切換的自適應佈局
    var itemControlsLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing8))
            : AnyLayout(HStackLayout(alignment: .center, spacing: LKSpacing.spacing12))
    }
}

// MARK: - Preview

#if DEBUG

#Preview {
    @Previewable @FocusState var focusedField: OrderEditViewState.FocusedField?

    let editor: OrderEditEditor = {
        var editor = OrderEditEditor.sample
        editor.form.items = [
            OrderEditItem(id: "item-1", name: "保濕化妝水", quantity: 2, unitPrice: 580),
        ]
        return editor
    }()
    let host = OrderEditStoreFactory.Handle(fixed: .makeSample(editor: editor)).host

    Form {
        OrderEditItemsSection(
            editor: editor,
            bindings: OrderEditBindings(host: host, editor: editor),
            send: { _ in },
            focusedField: $focusedField
        )
    }
}

#endif
