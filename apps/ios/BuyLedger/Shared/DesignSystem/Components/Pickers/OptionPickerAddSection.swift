//
//  OptionPickerAddSection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/17.
//

import SwiftUI

/// 顯示新增入口並處理名稱輸入，宿主自己的新增表單由宿主顯示
struct OptionPickerAddSection: View {

    // MARK: - Properties

    /// 名稱確認後關閉目前選擇器
    @Environment(\.dismiss) private var dismiss

    /// 新增名稱的輸入草稿
    @State private var draft = ""

    /// 是否顯示新增名稱的 alert
    @State private var isAddAlertPresented = false

    /// 新增項目的輸入方式與送出回呼
    let addition: OptionPickerSheet.Addition

    // MARK: - Body

    /// 顯示新增選項列，以 alert 輸入名稱時一併掛上對話框
    var body: some View {
        switch addition {
        case .prompt(let prompt, _):
            Section {
                addButton(prompt.buttonTitle) {
                    draft = ""
                    isAddAlertPresented = true
                }
            }
            .alert(prompt.title, isPresented: $isAddAlertPresented) {
                alertActions(prompt)
            } message: {
                Text(prompt.message)
            }

        case .button(let title, let isEnabled, let onTap):
            Section {
                addButton(title, action: onTap)
                    .disabled(!isEnabled)
            }
        }
    }
}

// MARK: - Private Views

private extension OptionPickerAddSection {

    /// 新增選項列
    ///
    /// - Parameters:
    ///   - title: 按鈕的標題
    ///   - action: 點擊時執行
    /// - Returns: 帶加號的按鈕
    func addButton(
        _ title: LocalizedStringResource,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            action()
        } label: {
            Label(title, systemImage: "plus.circle.fill")
        }
        .accessibilityIdentifier(BLAccessibilityID.OptionPicker.addButton)
    }

    /// 新增名稱的輸入欄、確認與取消操作
    ///
    /// - Parameter prompt: 輸入畫面的文案
    /// - Returns: alert 內的欄位與按鈕
    @ViewBuilder
    func alertActions(_ prompt: OptionPickerSheet.AddPrompt) -> some View {
        TextField(prompt.placeholder, text: $draft)
            .accessibilityIdentifier(BLAccessibilityID.OptionPicker.addAlertNameField)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()

        Button("orders.list.button.add") {
            addDraft()
        }
        .accessibilityIdentifier(BLAccessibilityID.OptionPicker.addAlertConfirmButton)
        .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

        Button("common.action.cancel", role: .cancel) {
            draft = ""
        }
        .accessibilityIdentifier(BLAccessibilityID.OptionPicker.addAlertCancelButton)
    }
}

// MARK: - Private Method

private extension OptionPickerAddSection {

    /// 送出修剪後的名稱、清空草稿並關閉選擇器
    func addDraft() {
        guard case .prompt(_, let onAdd) = addition else {
            return
        }
        let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return
        }
        onAdd(trimmed)
        draft = ""
        dismiss()
    }
}

// MARK: - Preview

#Preview("新增商品類別") {
    List {
        OptionPickerAddSection(
            addition: .prompt(
                .init(
                    buttonTitle: "orders.edit.label.addCategory",
                    title: "orders.edit.label.addItemCategory",
                    message: "orders.edit.message.enterNewItemCategory",
                    placeholder: "orders.edit.label.categoryName"
                )
            ) { _ in
            }
        )
    }
}
