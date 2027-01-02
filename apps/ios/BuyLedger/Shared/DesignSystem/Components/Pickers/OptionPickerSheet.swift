//
//  OptionPickerSheet.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/23.
//

import SwiftUI

/// 依選取與新增模式呈現字串選項的選擇器
struct OptionPickerSheet: View {

    // MARK: - Properties

    /// 用於關閉選擇器的 `dismiss` action
    ///
    /// - Note: 嵌入時返回上一頁，獨立 sheet 時關閉選擇器
    @Environment(\.dismiss) private var dismiss

    /// 搜尋欄目前的輸入
    @State private var searchText = ""

    /// 可用的新增入口
    ///
    /// - Note: `nil` 時隱藏新增按鈕
    private let addition: Addition?

    /// 單選或清除之後是否由選擇器自己返回
    private let dismissesAfterSelection: Bool

    /// 沒有符合選項時顯示的文案
    private let emptyState: EmptyState

    /// 是否沿用宿主的導覽堆疊
    private let isEmbedded: Bool

    /// 是否顯示搜尋欄
    private let isSearchEnabled: Bool

    /// 自訂顯示名稱與搜尋補充文字
    ///
    /// - Note: `nil` 時使用原值
    private let labeling: Labeling?

    /// 尚未套用搜尋的完整選項清單
    private let options: [String]

    /// 單選或多選的目前值與操作回呼
    private let selection: Selection

    /// 導覽列顯示的標題
    private let title: LocalizedStringResource

    // MARK: - Init

    /// 建立依選取與新增模式配置的選擇器
    ///
    /// - Parameters:
    ///   - title: 導覽列顯示的標題
    ///   - options: 可供選取的原始值清單
    ///   - selection: 單選或多選的目前值與操作回呼
    ///   - addition: 新增入口；`nil` 時不允許新增
    ///   - emptyState: 沒有符合選項時顯示的文案
    ///   - labeling: 自訂顯示名稱與搜尋補充文字
    ///   - isSearchEnabled: 是否顯示搜尋欄，預設 `false`
    ///   - isEmbedded: 是否嵌入既有導覽堆疊，預設 `false`
    ///   - dismissesAfterSelection: 單選或清除之後是否自己返回，預設 `true`；
    ///     宿主的導覽路徑會跟著選取結果清空時傳 `false`，避免多返回一層
    init(
        title: LocalizedStringResource,
        options: [String],
        selection: Selection,
        addition: Addition? = nil,
        emptyState: EmptyState,
        labeling: Labeling? = nil,
        isSearchEnabled: Bool = false,
        isEmbedded: Bool = false,
        dismissesAfterSelection: Bool = true
    ) {
        self.title = title
        self.options = options
        self.selection = selection
        self.addition = addition
        self.emptyState = emptyState
        self.labeling = labeling
        self.isSearchEnabled = isSearchEnabled
        self.isEmbedded = isEmbedded
        self.dismissesAfterSelection = dismissesAfterSelection
    }

    // MARK: - Body

    /// 依是否嵌入決定導覽堆疊的選項內容畫面
    var body: some View {
        if isEmbedded {
            searchableContent
        } else {
            NavigationStack {
                searchableContent
            }
        }
    }
}

// MARK: - Private Views

private extension OptionPickerSheet {

    /// 依搜尋開關決定是否套上共用搜尋欄的畫面內容
    ///
    /// - Note: 停用時不建立搜尋狀態
    @ViewBuilder
    var searchableContent: some View {
        if isSearchEnabled {
            listContent
                .blSearchable(text: $searchText, prompt: Text("common.action.action.search"))
        } else {
            listContent
        }
    }

    /// 清單內容：新增入口、選項與工具列
    var listContent: some View {
        List {
            if let addition {
                OptionPickerAddSection(addition: addition)
            }

            OptionPickerList(
                dismissesAfterSelection: dismissesAfterSelection,
                displayName: labeling?.displayName,
                emptyState: emptyState,
                options: filteredOptions,
                selection: selection
            )
        }
        .accessibilityIdentifier(BLAccessibilityID.OptionPicker.root)
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(Text(title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if case .multiple = selection {
                // 多選時立即套用，完成鍵結束選取
                ToolbarItem(placement: .confirmationAction) {
                    Button("common.action.button.done") {
                        dismiss()
                    }
                    .accessibilityIdentifier(BLAccessibilityID.OptionPicker.doneButton)
                }
            }

            // 嵌入時由宿主的返回鍵承接，獨立 sheet 才提供取消
            if !isEmbedded {
                cancelToolbarItem()
            }
        }
    }

    /// 建立獨立 sheet 使用的取消按鈕
    ///
    /// - Returns: 關閉目前選擇器的工具列項目
    @ToolbarContentBuilder
    func cancelToolbarItem() -> some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
            }
            .accessibilityLabel(Text("common.action.cancel"))
            .accessibilityIdentifier(BLAccessibilityID.OptionPicker.cancelButton)
        }
    }
}

// MARK: - Private Method

private extension OptionPickerSheet {

    /// 搜尋輸入篩出的選項清單
    ///
    /// - Note: 比對顯示名稱、補充文字與原值
    var filteredOptions: [String] {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return options
        }

        return options.filter { option in
            let displayText = labeling?.displayName(option) ?? option
            if displayText.localizedStandardContains(trimmed) {
                return true
            }
            if let keywords = labeling?.searchKeywords(option),
               keywords.localizedStandardContains(trimmed) {
                return true
            }
            return option.localizedStandardContains(trimmed)
        }
    }
}

// MARK: - Preview

#Preview("商品類別 (可新增)") {
    OptionPickerSheet(
        title: "orders.list.label.category1",
        options: ["3C", "美妝", "精品", "食品"],
        selection: .single(selected: "美妝") { _ in
        },
        addition: .prompt(
            .init(
                buttonTitle: "orders.edit.label.addCategory",
                title: "orders.edit.label.addItemCategory",
                message: "orders.edit.message.enterNewItemCategory",
                placeholder: "orders.edit.label.categoryName"
            )
        ) { _ in
        },
        emptyState: .init(
            title: "orders.edit.label.noCategories",
            description: "orders.edit.message.addFirstCategory"
        )
    )
}

#Preview("幣別 (不可新增、可搜尋)") {
    OptionPickerSheet(
        title: "orders.edit.label.selectCurrency",
        options: ["TWD", "USD", "JPY", "KRW", "EUR", "CNY"],
        selection: .single(selected: "TWD") { _ in
        },
        emptyState: .init(
            title: "orders.edit.label.noCurrencies",
            description: "orders.edit.message.internetConnectionRequired"
        ),
        labeling: CurrencyDisplayName(
            locale: AppLanguage.traditionalChinese.locale
        ).optionLabeling(),
        isSearchEnabled: true
    )
}

#Preview("類別篩選 (含清除選項、未選任何類別)") {
    OptionPickerSheet(
        title: "orders.list.label.category1",
        options: ["3C", "美妝", "精品", "食品", "保健", "零食", "書籍"],
        selection: .single(
            selected: "",
            onSelect: { _ in
            },
            clear: .init(title: "common.action.label.all") {
            }
        ),
        emptyState: .init(
            title: "orders.list.label.noMatchingCategories",
            description: "orders.filter.message.tryAnotherSearch"
        ),
        isSearchEnabled: true
    )
}

#Preview("類別篩選 (含清除選項、已選美妝)") {
    OptionPickerSheet(
        title: "orders.list.label.category1",
        options: ["3C", "美妝", "精品", "食品", "保健", "零食", "書籍"],
        selection: .single(
            selected: "美妝",
            onSelect: { _ in
            },
            clear: .init(title: "common.action.label.all") {
            }
        ),
        emptyState: .init(
            title: "orders.list.label.noMatchingCategories",
            description: "orders.filter.message.tryAnotherSearch"
        ),
        isSearchEnabled: true
    )
}

#Preview("商品類別 (多選模式)") {
    @Previewable @State var selections: Set<String> = ["美妝", "服飾"]

    OptionPickerSheet(
        title: "orders.list.label.category1",
        options: ["3C", "美妝", "服飾", "精品", "食品"],
        selection: .multiple(selections: selections) { option in
            if selections.contains(option) {
                selections.remove(option)
            } else {
                selections.insert(option)
            }
        },
        addition: .prompt(
            .init(
                buttonTitle: "orders.edit.label.addCategory",
                title: "orders.edit.label.addItemCategory",
                message: "orders.edit.message.enterNewItemCategory",
                placeholder: "orders.edit.label.categoryName"
            )
        ) { _ in
        },
        emptyState: .init(
            title: "orders.edit.label.noCategories",
            description: "orders.edit.message.addFirstCategory"
        )
    )
}

#Preview("空狀態") {
    OptionPickerSheet(
        title: "orders.list.label.category1",
        options: [],
        selection: .single(selected: "") { _ in
        },
        emptyState: .init(
            title: "orders.edit.label.noCategories",
            description: "orders.edit.message.addFirstCategory"
        )
    )
}

#Preview("付款方式新增") {
    OptionPickerSheet(
        title: "orders.list.label.selectPaymentMethod",
        options: ["現金", "信用卡"],
        selection: .single(selected: "現金") { _ in
        },
        addition: .button(title: "orders.edit.label.addPaymentMethod", isEnabled: true) {
        },
        emptyState: .init(
            title: "orders.edit.label.noPaymentMethods",
            description: "orders.edit.message.addFirstPaymentMethod"
        )
    )
}
