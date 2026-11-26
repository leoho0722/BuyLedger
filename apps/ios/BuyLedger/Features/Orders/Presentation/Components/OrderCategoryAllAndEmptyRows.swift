//
//  OrderCategoryAllAndEmptyRows.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/19.
//

import SwiftUI

/// 呈現「全部」列與無符合類別時的空狀態列，不綁 store，由宿主放在同一個 section 內並以 closure 溝通
struct OrderCategoryAllAndEmptyRows: View {

    // MARK: - Properties

    /// 「全部」列的 accessibility identifier
    let allIdentifier: String

    /// 是否沒有任何選取類別，為真時「全部」列標記為已選取
    let isAllSelected: Bool

    /// 目前分組是否為空，為真時顯示空狀態列
    let isEmpty: Bool

    /// 點「全部」列的動作
    let onAllTapped: () -> Void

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
            onAllTapped()
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: BLSpacing.small) {
                Image(systemName: "tag")
                    .foregroundStyle(.blAccent)
                    .accessibilityHidden(true)

                Text("common.action.label.all")
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(.blLabel)

                Spacer()

                if isAllSelected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.blAccent)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, minHeight: BLHitTarget.minimum, alignment: .leading)
            .blTextStyle(.body)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isAllSelected ? .isSelected : [])
        .accessibilityIdentifier(allIdentifier)
    }

    /// 沒有符合類別時的空狀態
    var emptyState: some View {
        ContentUnavailableView(
            "orders.list.label.matchingCategories",
            systemImage: "tray",
            description: Text("orders.filter.message.tryAnotherSearch")
        )
    }
}

// MARK: - Preview

#Preview("全部與空狀態列") {
    List {
        OrderCategoryAllAndEmptyRows(
            allIdentifier: "preview.all",
            isAllSelected: true,
            isEmpty: false
        ) {
        }
    }
}
