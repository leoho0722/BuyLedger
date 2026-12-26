//
//  SyntheticOrderListView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import SwiftUI

#if DEBUG

/// 合成訂單清單的內容：輸入欄、搜尋與依日期分組的列
struct SyntheticOrderListView: View {

    // MARK: - Properties

    /// 目前持有鍵盤焦點的欄位
    @FocusState private var focusedField: Field?

    /// 金額欄的綁定；格式錯誤時為 `nil`，只顯示空值
    private let amount: Binding<Decimal>?

    /// 自由文字欄的綁定
    private let note: Binding<String>

    /// 使用者按下儲存
    private let onSave: () -> Void

    /// 最近一次儲存的自由文字；還沒有儲存時為 `nil`
    private let savedNote: String?

    /// 搜尋文字的綁定
    private let searchText: Binding<String>

    /// 畫面要顯示的值
    private let viewState: SyntheticOrderListViewState

    // MARK: - Init

    /// 建立清單內容
    ///
    /// - Parameters:
    ///   - viewState: 畫面要顯示的值
    ///   - savedNote: 最近一次儲存的自由文字
    ///   - searchText: 搜尋文字的綁定
    ///   - note: 自由文字欄的綁定
    ///   - amount: 金額欄的綁定；格式錯誤時傳 `nil`
    ///   - onSave: 使用者按下儲存
    init(
        viewState: SyntheticOrderListViewState,
        savedNote: String?,
        searchText: Binding<String>,
        note: Binding<String>,
        amount: Binding<Decimal>?,
        onSave: @escaping () -> Void
    ) {
        self.viewState = viewState
        self.savedNote = savedNote
        self.searchText = searchText
        self.note = note
        self.amount = amount
        self.onSave = onSave
    }

    // MARK: - Body

    /// 輸入欄與列放在同一個清單，搜尋欄在導覽列
    var body: some View {
        List {
            inputRows

            orderRows
        }
        .listStyle(.plain)
        .accessibilityIdentifier(BLAccessibilityID.SyntheticOrderList.root)
        .blSearchable(
            text: searchText,
            prompt: Text("orders.list.placeholder.searchCustomersOrder")
        )
        .navigationTitle(Text("orders.list.title"))
        .toolbar {
            listToolbar
        }
    }
}

// MARK: - Private Views

private extension SyntheticOrderListView {

    /// 自由文字欄、金額欄與最近一次儲存的內容
    @ViewBuilder
    var inputRows: some View {
        BLTextField(
            "orders.detail.label.notes",
            text: note,
            focus: $focusedField,
            equals: .note
        )
        .accessibilityIdentifier(BLAccessibilityID.SyntheticOrderList.noteField)

        amountRow

        if let savedNote {
            Text(savedNote)
                .accessibilityIdentifier(BLAccessibilityID.SyntheticOrderList.savedNote)
        }
    }

    /// 金額欄；格式錯誤時顯示空值，不提供編輯
    @ViewBuilder
    var amountRow: some View {
        if let amount {
            BLNumberField(
                "orders.edit.label.customerPayment",
                value: amount,
                format: .number.precision(.fractionLength(0...2)).grouping(.never),
                focus: $focusedField,
                equals: .amount
            )
            .keyboardType(.decimalPad)
            .accessibilityIdentifier(BLAccessibilityID.SyntheticOrderList.amountField)
        } else {
            Text(verbatim: "—")
                .accessibilityLabel(Text("orders.edit.label.customerPayment"))
                .accessibilityValue(Text(verbatim: "—"))
        }
    }

    /// 依日期分組的列
    var orderRows: some View {
        ForEach(viewState.sections) { section in
            SyntheticOrderDateHeader(date: section.date)

            ForEach(section.rows) { row in
                SyntheticOrderRowView(row: row)
            }
        }
    }

    /// 儲存與數字鍵盤的完成鍵
    @ToolbarContentBuilder
    var listToolbar: some ToolbarContent {
        ToolbarItem(placement: .confirmationAction) {
            Button {
                onSave()
            } label: {
                Image(systemName: "checkmark")
            }
            .accessibilityLabel(Text("orders.edit.button.save"))
            .accessibilityIdentifier(BLAccessibilityID.SyntheticOrderList.saveButton)
            .disabled(!viewState.canSave)
        }

        if focusedField == .amount {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()

                Button {
                    focusedField = nil
                } label: {
                    Image(systemName: "checkmark")
                }
                .accessibilityIdentifier(BLAccessibilityID.Common.keyboardDoneButton)
                .accessibilityLabel(Text("common.action.button.done"))
            }
        }
    }
}

// MARK: - Nested Types

private extension SyntheticOrderListView {

    /// 可以取得鍵盤焦點的欄位
    enum Field: Hashable {

        /// 自由文字欄
        case note

        /// 金額欄
        case amount
    }
}

// MARK: - Preview

#Preview("金額正常") {
    NavigationStack {
        SyntheticOrderListView(
            viewState: SyntheticOrderListViewState(
                searchText: "",
                generation: 1,
                note: "已付訂金",
                amount: 300,
                sections: []
            ),
            savedNote: nil,
            searchText: .constant(""),
            note: .constant("已付訂金"),
            amount: .constant(300),
            onSave: {}
        )
    }
}

#Preview("金額格式錯誤") {
    NavigationStack {
        SyntheticOrderListView(
            viewState: SyntheticOrderListViewState(
                searchText: "",
                generation: 1,
                note: "已付訂金",
                amount: nil,
                sections: []
            ),
            savedNote: "已付訂金",
            searchText: .constant(""),
            note: .constant("已付訂金"),
            amount: nil,
            onSave: {}
        )
    }
}

#endif
