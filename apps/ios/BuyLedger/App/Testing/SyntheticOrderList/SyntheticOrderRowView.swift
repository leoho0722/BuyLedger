//
//  SyntheticOrderRowView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import SwiftUI

#if DEBUG

/// 合成訂單清單的一列，版面與顯示的內容和訂單清單的列相同
struct SyntheticOrderRowView: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 要顯示的列
    let row: SyntheticOrderRowValue

    // MARK: - Body

    /// 一列的畫面內容
    var body: some View {
        HStack(spacing: BLSpacing.medium) {
            // 姓名就在同一列，頭像標為裝飾避免被朗讀兩次
            BLAvatar(
                name: row.customerName,
                initials: row.customerInitials,
                size: BLListMetrics.avatarSize,
                isDecorative: true
            )

            leadingColumn
                .frame(maxWidth: .infinity, alignment: .leading)

            trailingColumn
        }
        .padding(.vertical, BLSpacing.extraSmall)
        .accessibilityElement(children: .combine)
        .accessibilityValue(
            Text(verbatim: "\(row.totalText(locale: locale)) \(row.profitText(locale: locale))")
        )
    }
}

// MARK: - Private Views

private extension SyntheticOrderRowView {

    /// 客戶名稱、商品摘要與類別
    var leadingColumn: some View {
        VStack(alignment: .leading, spacing: BLSpacing.small) {
            Text(row.customerName)
                .fixedSize(horizontal: false, vertical: true)
                .font(BLTypographyStyle.subhead.font.weight(.semibold))

            Text(row.itemSummary)
                .fixedSize(horizontal: false, vertical: true)
                .blTextStyle(.footnote)
                .foregroundStyle(.blSecondaryLabel)

            BLTagPill(row.category, systemImage: "tag")
        }
    }

    /// 狀態、實收與獲利
    var trailingColumn: some View {
        VStack(alignment: .trailing, spacing: BLSpacing.extraSmall) {
            if let status = row.status {
                BLStatusPill(status.title, tone: status.tone)
            }

            // 金額已放入 `accessibilityValue`，避免重複朗讀
            Text(row.totalText(locale: locale))
                .font(BLTypographyStyle.subhead.font.weight(.semibold))
                .monospacedDigit()
                .accessibilityHidden(true)

            Text(row.profitText(locale: locale))
                .font(BLTypographyStyle.caption.font.weight(.semibold))
                .monospacedDigit()
                .accessibilityHidden(true)
        }
    }
}

// MARK: - Preview

#Preview {
    List {
        SyntheticOrderRowView(
            row: SyntheticOrderRowValue(
                id: "SYN-000001",
                customerName: "customer 1",
                customerInitials: "C1",
                itemSummary: "Item 1 x1\nItem 2 x2\nItem 3 x3",
                category: "Beauty",
                status: .confirmed,
                total: 1_000.25,
                profit: nil
            )
        )
    }
}

#endif
