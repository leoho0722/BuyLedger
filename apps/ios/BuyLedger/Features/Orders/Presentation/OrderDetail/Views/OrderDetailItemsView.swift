//
//  OrderDetailItemsView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/9.
//

import SwiftUI

/// 訂單詳情的商品明細區段，標題置於卡片外
struct OrderDetailItemsView: View {

    // MARK: - Properties

    /// 目前的動態字級，無障礙字級時商品名稱與小計上下排列
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 目前選用的語系
    @Environment(\.locale) private var locale

    /// 目前詳情顯示的訂單
    let order: LedgerOrder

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
        VStack(alignment: .leading, spacing: BLSpacing.small) {
            Text("orders.detail.label.itemDetails")
                .blTextStyle(.headline)

            itemsCard
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 包覆商品明細列的卡片
    @ViewBuilder
    var itemsCard: some View {
        BLCard(padding: 0) {
            itemRows
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 商品列序列，不含外層卡片
    @ViewBuilder
    var itemRows: some View {
        VStack(spacing: 0) {
            ForEach(order.items) { item in
                itemRow(item)

                if item.id != order.items.last?.id {
                    Divider()
                }
            }
        }
    }

    /// 顯示一項商品的名稱、數量與小計
    ///
    /// - Parameter item: 要顯示的商品
    /// - Returns: 商品明細列
    func itemRow(_ item: LedgerOrderItem) -> some View {
        itemLayout {
            VStack(alignment: .leading, spacing: BLSpacing.extraSmall) {
                Text(item.name)
                    .font(BLTypographyStyle.subhead.font.weight(.semibold))

                Text(
                    LocalizedStringResource(
                        "orders.detail.label.quantity",
                        defaultValue: "\(item.quantity)"
                    )
                )
                .blTextStyle(.caption)
                .foregroundStyle(.blSecondaryLabel)
            }

            Spacer()

            Text(
                item.subtotal.formatted(
                    .currency(code: order.currency.code)
                        .precision(.fractionLength(0))
                        .locale(locale)
                )
            )
            .font(BLTypographyStyle.subhead.font.weight(.semibold))
            .monospacedDigit()
        }
        .fixedSize(horizontal: false, vertical: dynamicTypeSize.isAccessibilitySize)
        .padding()
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Private Method

private extension OrderDetailItemsView {

    /// 商品列的排列版面，標準字級以第一行文字基線橫排，無障礙字級時上下排列
    var itemLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
    }
}

// MARK: - Preview

#Preview("訂單詳情區段") {
    OrderDetailItemsView(order: LedgerOrder.sampleOrders[0])
}
