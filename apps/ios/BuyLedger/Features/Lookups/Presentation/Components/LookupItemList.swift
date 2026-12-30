//
//  LookupItemList.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/24.
//

import LeoKit
import SwiftUI

/// 呈現主檔的清單、狀態訊息與項目操作，每列的內容、頁尾說明與編輯入口的動作種類由呼叫端決定
struct LookupItemList<RowContent: View>: View {

    // MARK: - Properties

    /// App 語言的 `locale`，用來解析空狀態的文字
    @Environment(\.locale) private var locale

    /// 清單底部的說明文字，`nil` 代表不顯示
    let footerText: LocalizedStringResource?

    /// 是否已經讀到主檔；還沒讀到時不顯示項目、筆數與空狀態
    let hasLoaded: Bool

    /// 最近一次讀取是否失敗，失敗時在清單上方顯示訊息
    let hasLoadFailed: Bool

    /// 目前主檔項目名稱
    let items: [String]

    /// 主檔種類，決定空狀態的標題與說明文字
    let kind: LookupCatalogKind

    /// 刪除項目的動作
    let onDelete: (String) -> Void

    /// 編輯或重新命名項目的動作
    let onEdit: (String) -> Void

    /// 列的主要動作種類，決定編輯入口是編輯還是重新命名
    let rowAction: LookupItemRowAction

    /// 每列的內容，依項目名稱產生，例如名稱與付款方式分類
    let rowContent: (String) -> RowContent

    // MARK: - Init

    /// 建立可自訂列內容與操作的主檔清單
    ///
    /// - Parameters:
    ///   - footerText: 清單底部的說明文字
    ///   - hasLoaded: 是否已經讀到主檔
    ///   - hasLoadFailed: 最近一次讀取是否失敗
    ///   - items: 目前主檔項目名稱
    ///   - kind: 主檔種類
    ///   - rowAction: 列的主要動作種類
    ///   - rowContent: 依項目名稱建立列內容的動作
    ///   - onDelete: 刪除項目的動作
    ///   - onEdit: 編輯或重新命名項目的動作
    init(
        footerText: LocalizedStringResource?,
        hasLoaded: Bool,
        hasLoadFailed: Bool,
        items: [String],
        kind: LookupCatalogKind,
        rowAction: LookupItemRowAction,
        @ViewBuilder rowContent: @escaping (String) -> RowContent,
        onDelete: @escaping (String) -> Void,
        onEdit: @escaping (String) -> Void
    ) {
        self.footerText = footerText
        self.hasLoaded = hasLoaded
        self.hasLoadFailed = hasLoadFailed
        self.items = items
        self.kind = kind
        self.onDelete = onDelete
        self.onEdit = onEdit
        self.rowAction = rowAction
        self.rowContent = rowContent
    }

    // MARK: - Body

    /// 顯示主檔清單
    var body: some View {
        List {
            if hasLoadFailed {
                loadFailureSection
            }

            if hasLoaded {
                itemSection
            } else if !hasLoadFailed {
                loadingSection
            }
        }
        .blReadableScrollContent(.text)
    }
}

// MARK: - Private Views

private extension LookupItemList {

    /// 主檔載入失敗時顯示的訊息列
    var loadFailureSection: some View {
        Section {
            Text("orders.lookup.message.optionsLoadFailed")
                .foregroundStyle(LKColor.dangerInk)
                .accessibilityIdentifier(BLAccessibilityID.LookupManagement.loadFailureMessage)
        }
    }

    /// 第一次讀取還沒有結果時的進度指示，很快讀到時不會出現
    var loadingSection: some View {
        Section {
            BLDelayedProgressView()
                .frame(maxWidth: .infinity)
        }
        .listRowBackground(Color.clear)
    }

    /// 主檔項目、筆數標題與頁尾說明
    var itemSection: some View {
        Section {
            if items.isEmpty {
                LKEmptyState(
                    AppLanguage.resolve(kind.emptyTitle, locale: locale),
                    systemImage: "tray",
                    message: AppLanguage.resolve(kind.emptyDescription, locale: locale)
                )
            } else {
                ForEach(items, id: \.self) { item in
                    rowContent(item)
                        .accessibilityIdentifier(BLAccessibilityID.LookupManagement.row(item))
                        .contextMenu {
                            renameOrEditButton(for: item)

                            deleteButton(for: item, role: .destructive)
                        }
                        .swipeActions(edge: .trailing) {
                            // 不用 destructive 角色，系統會先移除列，確認後再刪除會因列數不符而閃退
                            deleteButton(for: item, role: nil)
                                .tint(.blRed)

                            renameOrEditButton(for: item)
                                .tint(.blOrange)
                        }
                }
            }
        } header: {
            Text(
                LocalizedStringResource(
                    "orders.lookup.label.itemsCreated",
                    defaultValue: "\(items.count)"
                )
            )
            .accessibilityIdentifier(BLAccessibilityID.LookupManagement.itemCountHeader)
        } footer: {
            if let footerText {
                Text(footerText)
                    .font(LKFont.footnote)
                    .foregroundStyle(LKColor.textSecondary)
            }
        }
    }

    /// 依列的動作種類建立編輯或重新命名按鈕
    ///
    /// - Parameter item: 目標項目名稱
    /// - Returns: 對應的操作按鈕
    func renameOrEditButton(for item: String) -> some View {
        let title: LocalizedStringResource
        let identifier: String
        switch rowAction {
        case .edit:
            title = "common.action.button.edit"
            identifier = BLAccessibilityID.LookupManagement.editButton(item)

        case .rename:
            title = "orders.lookup.label.rename"
            identifier = BLAccessibilityID.LookupManagement.renameButton(item)
        }
        return Button {
            onEdit(item)
        } label: {
            Label(title, systemImage: "pencil")
        }
        .accessibilityIdentifier(identifier)
    }

    /// 建立刪除項目的按鈕
    ///
    /// - Parameters:
    ///   - item: 目標項目名稱
    ///   - role: 按鈕角色，`nil` 代表一般按鈕
    /// - Returns: 刪除按鈕
    func deleteButton(for item: String, role: ButtonRole?) -> some View {
        Button(role: role) {
            onDelete(item)
        } label: {
            Label("common.action.button.delete", systemImage: "trash")
        }
        .accessibilityIdentifier(BLAccessibilityID.LookupManagement.deleteButton(item))
    }
}

// MARK: - Preview

#Preview("一般主檔有資料") {
    NavigationStack {
        LookupItemList(
            footerText: nil,
            hasLoaded: true,
            hasLoadFailed: false,
            items: ["服飾", "美妝", "精品"],
            kind: .category,
            rowAction: .rename
        ) {
            Text($0)
        } onDelete: { _ in
        } onEdit: { _ in
        }
    }
}

#Preview("一般主檔讀取中") {
    NavigationStack {
        LookupItemList(
            footerText: nil,
            hasLoaded: false,
            hasLoadFailed: false,
            items: [],
            kind: .category,
            rowAction: .rename
        ) {
            Text($0)
        } onDelete: { _ in
        } onEdit: { _ in
        }
    }
}

#Preview("付款方式含徽章與說明") {
    let classificationForName: (String) -> PaymentMethodFlags? = {
        switch $0 {
        case "無卡分期":
            PaymentMethodFlags(isCardless: true, isBankTransfer: false)

        case "銀行匯款":
            PaymentMethodFlags(isCardless: false, isBankTransfer: true)

        default:
            PaymentMethodFlags.none
        }
    }
    return NavigationStack {
        LookupItemList(
            footerText: "orders.lookup.message.paymentMethodGuide",
            hasLoaded: true,
            hasLoadFailed: false,
            items: [
                "信用卡",
                "無卡分期",
                "銀行匯款",
            ],
            kind: .paymentMethod,
            rowAction: .edit
        ) {
            LookupItemRow(classification: classificationForName($0), name: $0)
        } onDelete: { _ in
        } onEdit: { _ in
        }
        .navigationTitle("orders.list.label.paymentMethod")
    }
}
