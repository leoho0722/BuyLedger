//
//  OrderRowView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import LeoKit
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
        HStack(spacing: LKSpacing.spacing12) {
            avatar

            VStack(alignment: .leading, spacing: LKSpacing.spacing8) {
                nameText

                if isShowingDate {
                    dateText
                }

                summaryText

                if !categoriesTagText.isEmpty {
                    categoriesBadge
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
        .padding(.vertical, LKSpacing.spacing4)
        // 將複合列合併為單一朗讀單位
        .accessibilityElement(children: .combine)
        // 合併列的關鍵數值放在 `accessibilityValue`，讓 UI 測試讀取
        .accessibilityValue(accessibilityValueText)
    }
}

// MARK: - Private Views

private extension OrderRowView {

    /// 客戶頭像，姓名就在同一列，所以只作裝飾、不朗讀
    var avatar: some View {
        LKAvatar(name: content.customerName, isDecorative: true)
            // 頭像的邊長固定，首字再放大會被截斷；完整的姓名就在旁邊並隨字級放大
            .dynamicTypeSize(...DynamicTypeSize.large)
    }

    /// 訂單的客戶名稱
    var nameText: some View {
        // 名稱完整顯示，長字串需要換行
        // `fixedSize` 讓文字使用可用寬度並向下延伸
        Text(content.customerName)
            .fixedSize(horizontal: false, vertical: true)
            .font(LKFont.label)
            .foregroundStyle(LKColor.textPrimary)
    }

    /// 列表使用的短日期文字
    var dateText: some View {
        Text(
            content.date.formatted(
                .dateTime.month(.defaultDigits).day(.defaultDigits).locale(locale)
            )
        )
        .font(LKFont.caption)
        .foregroundStyle(LKColor.textSecondary)
    }

    /// 訂單的商品摘要，每項商品一行；沒有商品時依畫面語言顯示說明
    var summaryText: some View {
        Group {
            if let itemSummary = content.itemSummary {
                Text(verbatim: itemSummary)
            } else {
                Text("orders.general.label.unnamedItem")
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .font(LKFont.footnote)
        .foregroundStyle(LKColor.textSecondary)
    }

    /// 商品類別標記，圖示不朗讀
    var categoriesBadge: some View {
        LKBadge(categoriesTagText, systemImage: "tag")
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: categoriesTagText))
    }

    /// 右欄內容，依 ``OrderRowContent/Trailing`` 變體切換
    @ViewBuilder
    var trailingColumn: some View {
        switch content.trailing {
        case .statusAndProfit(let status, let revenue, let profit):
            VStack(alignment: trailingAlignment, spacing: LKSpacing.spacing4) {
                LKBadge(
                    AppLanguage(locale: locale).resolve(status.title),
                    tone: OrderStatusStyle.tone(for: status),
                    showsDot: true
                )

                // 金額已放入 `accessibilityValue`，避免重複朗讀
                Text(OptionalPlaceholderFormatStyle(.twd(locale: locale)).format(revenue))
                    .font(LKFont.label)
                    .monospacedDigit()
                    .foregroundStyle(LKColor.textPrimary)
                    .blSingleLineAmount()
                    .accessibilityHidden(true)

                Text(
                    OptionalPlaceholderFormatStyle(
                        .twd(locale: locale).sign(strategy: .always(showZero: true))
                    )
                    .format(profit)
                )
                .font(LKFont.labelSm)
                .foregroundStyle(profitColor(for: profit))
                .monospacedDigit()
                .blSingleLineAmount()
                .accessibilityHidden(true)
            }

        case .chargedAmount(let amount):
            VStack(alignment: trailingAlignment, spacing: LKSpacing.spacing4) {
                // 金額已放入 `accessibilityValue`，避免重複朗讀
                Text(OptionalPlaceholderFormatStyle(.twd(locale: locale)).format(amount))
                    .font(LKFont.label)
                    .monospacedDigit()
                    .foregroundStyle(LKColor.textPrimary)
                    .blSingleLineAmount()
                    .accessibilityHidden(true)

                Text("orders.edit.label.customerPayment")
                    .font(LKFont.caption)
                    .foregroundStyle(LKColor.textSecondary)
            }
        }
    }
}

// MARK: - Computed Properties

extension OrderRowView {

    /// 讓列間分隔線對齊文字起點的左側縮排，含呼叫端加在列外的水平內距
    static var dividerInset: CGFloat {
        LKSpacing.spacing16 + LKSize.avatarMd + LKSpacing.spacing12
    }
}

// MARK: - Private Method

private extension OrderRowView {

    /// 右欄的對齊：一般字級靠右，輔助使用的字級移到左欄下方後靠左
    var trailingAlignment: HorizontalAlignment {
        dynamicTypeSize.isAccessibilitySize ? .leading : .trailing
    }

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
            return OptionalPlaceholderFormatStyle(.twd(locale: locale)).format(amount)
        }
    }

    /// 損益文字的顏色，獲利與零為綠、虧損為紅，沒有金額時為次要文字色
    ///
    /// - Parameter profit: 獲利，來源讀不懂時為 `nil`
    /// - Returns: 損益文字的顏色
    func profitColor(for profit: Decimal?) -> Color {
        guard let profit else {
            return LKColor.textSecondary
        }
        return profit >= 0 ? LKColor.successInk : LKColor.dangerInk
    }
}

// MARK: - Preview

#if DEBUG

#Preview("訂單列") {
    List {
        OrderRowView(content: OrderRowContent(LedgerOrder.sampleOrders[0]))

        OrderRowView(content: OrderRowContent(mergeCandidate: LedgerOrder.sampleOrders[0]))
    }
}

#endif
