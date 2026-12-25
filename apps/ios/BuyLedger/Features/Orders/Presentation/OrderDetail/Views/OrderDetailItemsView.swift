//
//  OrderDetailItemsView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/9.
//

import LeoKit
import SwiftUI

/// 訂單詳情的商品明細區段，標題置於卡片外
struct OrderDetailItemsView: View {

    // MARK: - Properties

    /// 目前的動態字級，無障礙字級時商品名稱與小計上下排列
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 目前選用的語系
    @Environment(\.locale) private var locale

    /// 依訂單順序排列的商品
    let items: [OrderDetailItem]

    /// 小計採用的交易幣別代碼
    let currencyCode: String

    // MARK: - Body

    /// 以分隔線區分各項商品的名稱、數量與小計明細區段
    var body: some View {
        itemList
    }
}

// MARK: - Private Views

private extension OrderDetailItemsView {

    /// 區段標題與商品明細卡片
    @ViewBuilder
    var itemList: some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing8) {
            Text("orders.detail.label.itemDetails")
                .font(LKFont.headline)
                .foregroundStyle(LKColor.textPrimary)

            itemsCard
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 包覆商品明細列的卡片
    @ViewBuilder
    var itemsCard: some View {
        LKCard(flush: true) {
            itemRows
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 商品列序列，不含外層卡片
    @ViewBuilder
    var itemRows: some View {
        VStack(spacing: LKSpacing.spacing0) {
            ForEach(items) { item in
                itemRow(item)

                if item.id != items.last?.id {
                    Divider()
                }
            }
        }
    }

    /// 顯示一項商品的名稱、數量與小計
    ///
    /// - Parameter item: 要顯示的商品
    /// - Returns: 商品明細列
    func itemRow(_ item: OrderDetailItem) -> some View {
        itemLayout {
            VStack(alignment: .leading, spacing: LKSpacing.spacing4) {
                Text(item.name)
                    .font(LKFont.subhead.weight(.semibold))
                    .foregroundStyle(LKColor.textPrimary)

                Text(
                    LocalizedStringResource(
                        "orders.detail.label.quantity",
                        defaultValue: "\(item.quantity)"
                    )
                )
                .font(LKFont.caption)
                .foregroundStyle(LKColor.textSecondary)
            }

            Spacer()

            Text(
                OptionalPlaceholderFormatStyle(
                    Decimal.FormatStyle.Currency(code: currencyCode, locale: locale)
                        .precision(.fractionLength(0))
                )
                .format(item.subtotal)
            )
            .font(LKFont.subhead.weight(.semibold))
            .foregroundStyle(LKColor.textPrimary)
            .monospacedDigit()
            .blSingleLineAmount()
        }
        .fixedSize(horizontal: false, vertical: dynamicTypeSize.isAccessibilitySize)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(LKSpacing.spacing16)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Private Method

private extension OrderDetailItemsView {

    /// 商品列的排列版面，標準字級以第一行文字基線橫排，無障礙字級時上下排列
    var itemLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing0))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
    }
}

// MARK: - Preview

#if DEBUG

#Preview("訂單詳情區段") {
    OrderDetailItemsView(
        items: OrderDetailContent.sample.items,
        currencyCode: OrderDetailContent.sample.currencyCode
    )
}

#endif
