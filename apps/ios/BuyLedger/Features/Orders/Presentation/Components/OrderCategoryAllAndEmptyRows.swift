//
//  OrderCategoryAllAndEmptyRows.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/19.
//

import LeoKit
import SwiftUI

/// 呈現「全部」列與無符合類別時的空狀態列，不綁 store，由宿主放在同一個 section 內並以 closure 溝通
struct OrderCategoryAllAndEmptyRows: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 「全部」列的 accessibility identifier
    let allOptionIdentifier: String

    /// 是否沒有任何選取類別，為真時「全部」列標記為已選取
    let isAllOptionSelected: Bool

    /// 目前分組是否為空，為真時顯示空狀態列
    let isEmpty: Bool

    /// 點「全部」列的動作
    let onAllOptionTapped: () -> Void

    // MARK: - Body

    /// 「全部」列在前，空狀態列在後
    var body: some View {
        allButton

        if isEmpty {
            emptyState
        }
    }
}

// MARK: - Private Views

private extension OrderCategoryAllAndEmptyRows {

    /// 「全部」列，沒有選取任何類別時顯示勾號並標記為已選取
    var allButton: some View {
        Button {
            onAllOptionTapped()
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: LKSpacing.spacing8) {
                Image(systemName: "tag")
                    .foregroundStyle(LKColor.brand)
                    .accessibilityHidden(true)

                Text("common.action.label.all")
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(LKColor.textPrimary)

                Spacer()

                if isAllOptionSelected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(LKColor.brand)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, minHeight: LKSize.tapMinIos, alignment: .leading)
            .font(LKFont.body)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isAllOptionSelected ? .isSelected : [])
        .accessibilityIdentifier(allOptionIdentifier)
    }

    /// 沒有符合類別時的空狀態
    var emptyState: some View {
        LKEmptyState(
            AppLanguage(locale: locale).resolve("orders.list.label.noMatchingCategories"),
            systemImage: "tray",
            message: AppLanguage(locale: locale).resolve("orders.filter.message.tryAnotherSearch")
        )
    }
}

// MARK: - Preview

#Preview("全部與空狀態列") {
    List {
        OrderCategoryAllAndEmptyRows(
            allOptionIdentifier: "preview.all",
            isAllOptionSelected: true,
            isEmpty: false
        ) {
        }
    }
}
