//
//  OrderRowView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import SwiftUI

/// 訂單列表中的單列摘要
struct OrderRowView: View {

    // MARK: - Properties

    /// 目前的動態字級；無障礙字級下改變列的結構
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 要顯示的值
    let content: OrderRowContent

    /// 是否在列內顯示訂購日期
    var isShowingDate: Bool = true

    // MARK: - Body

    /// 訂單列的畫面內容
    var body: some View {
        HStack(spacing: BLSpacing.medium) {
            // 姓名就在同一列，頭像屬重複資訊；標為裝飾避免被朗讀兩次
            BLAvatar(
                name: content.customerName,
                initials: content.customerInitials,
                size: BLListMetrics.avatarSize,
                isDecorative: true
            )

            VStack(alignment: .leading, spacing: BLSpacing.small) {
                nameText

                if isShowingDate {
                    dateText
                }

                summaryText

                if !categoriesTagText.isEmpty {
                    tagPill
                }

                // 無障礙字級時將右欄移到左欄下方
                if dynamicTypeSize.isAccessibilitySize {
                    trailingColumn
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // 一般字級時將右欄放在同一列
            if !dynamicTypeSize.isAccessibilitySize {
                trailingColumn
            }
        }
        .padding(.vertical, BLSpacing.extraSmall)
        // 將複合列合併為單一朗讀單位
        .accessibilityElement(children: .combine)
        // 合併列的關鍵數值放在 `accessibilityValue`，讓 UI 測試讀取
        .accessibilityValue(accessibilityValueText)
    }
}

// MARK: - Private Views

private extension OrderRowView {

    /// 訂單的客戶名稱
    var nameText: some View {
        // 名稱完整顯示，長字串需要換行
        // `fixedSize` 讓文字使用可用寬度並向下延伸
        Text(content.customerName)
            .fixedSize(horizontal: false, vertical: true)
            .font(BLTypographyStyle.subhead.font.weight(.semibold))
    }

    /// 列表使用的短日期文字
    var dateText: some View {
        Text(
            content.date.formatted(
                .dateTime.month(.defaultDigits).day(.defaultDigits).locale(locale)
            )
        )
        .blTextStyle(.caption)
        .foregroundStyle(.blSecondaryLabel)
    }

    /// 訂單的商品摘要，每項商品一行
    var summaryText: some View {
        Text(content.itemSummary)
            .fixedSize(horizontal: false, vertical: true)
            .blTextStyle(.footnote)
            .foregroundStyle(.blSecondaryLabel)
    }

    /// 類別 tag 膠囊
    var tagPill: some View {
        BLTagPill(categoriesTagText, systemImage: "tag")
    }

    /// 右欄內容，依 ``OrderRowContent/Trailing`` 變體切換
    @ViewBuilder
    var trailingColumn: some View {
        switch content.trailing {
        case .statusAndProfit(let status, let revenue, let profit):
            VStack(alignment: .trailing, spacing: BLSpacing.extraSmall) {
                BLStatusPill(status.title, tone: status.tone)

                // 金額已放入 `accessibilityValue`，避免重複朗讀
                Text(OptionalPlaceholderFormatStyle(.twd(locale: locale)).format(revenue))
                    .font(BLTypographyStyle.subhead.font.weight(.semibold))
                    .monospacedDigit()
                    .accessibilityHidden(true)

                Text(
                    OptionalPlaceholderFormatStyle(
                        .twd(locale: locale).sign(strategy: .always(showZero: true))
                    )
                    .format(profit)
                )
                .font(BLTypographyStyle.caption.font.weight(.semibold))
                .foregroundStyle(profitColor(for: profit))
                .monospacedDigit()
                .accessibilityHidden(true)
            }

        case .chargedAmount(let amount):
            VStack(alignment: .trailing, spacing: BLSpacing.extraSmall) {
                // 金額已放入 `accessibilityValue`，避免重複朗讀
                Text(amount.formatted(.twd(locale: locale)))
                    .font(BLTypographyStyle.subhead.font.weight(.semibold))
                    .monospacedDigit()
                    .accessibilityHidden(true)

                Text("orders.edit.label.customerPayment")
                    .blTextStyle(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
    }
}

// MARK: - Private Method

private extension OrderRowView {

    /// 類別 tag 顯示文字；沒有有效類別時為空字串
    var categoriesTagText: String {
        content.categories.formatted(.ideographicCommaList(omitsBlank: true))
    }

    /// 合併列朗讀的關鍵數值
    var accessibilityValueText: String {
        switch content.trailing {
        case .statusAndProfit(_, let revenue, let profit):
            return RevenueAndProfitFormatStyle(locale: locale).format(
                RevenueAndProfitFormatStyle.Amounts(revenue: revenue, profit: profit)
            )

        case .chargedAmount(let amount):
            return amount.formatted(.twd(locale: locale))
        }
    }

    /// 損益文字的顏色，獲利與零為綠、虧損為紅，沒有金額時為次要文字色
    ///
    /// - Parameter profit: 獲利，來源讀不懂時為 `nil`
    /// - Returns: 損益文字的顏色
    func profitColor(for profit: Decimal?) -> Color {
        guard let profit else {
            return .blSecondaryLabel
        }
        return profit >= 0 ? .blGreen : .blRed
    }
}

// MARK: - Preview

#Preview("訂單列") {
    List {
        OrderRowView(content: OrderRowContent(LedgerOrder.sampleOrders[0]))

        OrderRowView(content: OrderRowContent(mergeCandidate: LedgerOrder.sampleOrders[0]))
    }
}
