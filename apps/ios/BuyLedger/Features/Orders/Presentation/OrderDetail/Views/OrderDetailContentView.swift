//
//  OrderDetailContentView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/9.
//

import LeoKit
import SwiftUI

/// 訂單詳情的捲動內容，由上而下排列標頭、來源、財務摘要、無卡明細、成本拆解、商品明細與備註
struct OrderDetailContentView: View {

    // MARK: - Properties

    /// 目前的動態字級，用來在輔助字級堆疊標頭資訊
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 目前選用的語系
    @Environment(\.locale) private var locale

    /// 文字內容的最大可讀寬度，隨字級縮放
    @ScaledMetric(relativeTo: .body)
    private var readableWidth = BLReadableContentType.text.candidateMaximumWidth

    /// 訂單的顯示內容
    let content: OrderDetailContent

    // MARK: - Body

    /// 訂單資料與依內容顯示的選擇性明細卡片
    var body: some View {
        sections
    }
}

// MARK: - Private Views

private extension OrderDetailContentView {

    /// 由上而下排列詳情區段的捲動內容，寬度不超過可讀上限
    var sections: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: LKSpacing.spacing16) {
                    header
                        .frame(maxWidth: .infinity, alignment: .leading)

                    OrderDetailSourceView(
                        campaignNamesText: content.campaignNamesText,
                        categoriesText: content.categoriesText,
                        orderSourceText: content.orderSourceText
                    )
                    .frame(maxWidth: .infinity, alignment: .leading)

                    OrderDetailSummaryView(financials: content.financials)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if let cardless = content.cardless {
                        OrderDetailCardlessView(cardless: cardless)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if let costBreakdown = content.costBreakdown {
                        OrderDetailCostView(breakdown: costBreakdown)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    OrderDetailItemsView(
                        items: content.items,
                        currencyCode: content.currencyCode
                    )
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if let notes = content.notes {
                        OrderDetailNotesView(notes: notes)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, LKSpacing.spacing16)
                .padding(.vertical, LKSpacing.spacing16)
                .frame(width: min(max(proxy.size.width, 0), readableWidth), alignment: .topLeading)
                .frame(maxWidth: .infinity, alignment: .top)
            }
            .background(LKColor.bgCanvas)
            .accessibilityIdentifier(BLAccessibilityID.Orders.detailRoot)
            // 以顯示中的訂單識別碼作為詳情根的值，供 UI 測試核對目前路徑
            .accessibilityValue(Text(verbatim: content.id))
        }
        .background(LKColor.bgCanvas)
    }

    /// 訂單編號、狀態、日期與幣別的標頭
    var header: some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing8) {
            Text(content.displayID)
                .font(LKFont.footnote.monospacedDigit())
                .foregroundStyle(LKColor.textSecondary)

            headerMetadataLayout {
                LKBadge(
                    AppLanguage.resolve(content.status.title, locale: locale),
                    tone: OrderStatusStyle.tone(for: content.status),
                    showsDot: true
                )

                HStack(spacing: LKSpacing.spacing8) {
                    Text(
                        content.date.formatted(
                            .dateTime.month(.defaultDigits).day(.defaultDigits).locale(locale)
                        )
                    )
                    .fixedSize(horizontal: false, vertical: true)
                    .font(LKFont.footnote)
                    .foregroundStyle(LKColor.textSecondary)

                    Text(verbatim: "·")
                        .foregroundStyle(LKColor.textSecondary)

                    Text(content.currencyCode.formatted(.currencyName(locale: locale)))
                        .fixedSize(horizontal: false, vertical: true)
                        .font(LKFont.footnote)
                        .foregroundStyle(LKColor.textSecondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Private Method

private extension OrderDetailContentView {

    /// 標準字級橫排、輔助字級直向的標頭資訊版面
    var headerMetadataLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing8))
            : AnyLayout(HStackLayout(alignment: .center, spacing: LKSpacing.spacing8))
    }
}

// MARK: - Preview

#if DEBUG

#Preview("訂單詳情區段") {
    OrderDetailContentView(content: .sample)
}

#endif
