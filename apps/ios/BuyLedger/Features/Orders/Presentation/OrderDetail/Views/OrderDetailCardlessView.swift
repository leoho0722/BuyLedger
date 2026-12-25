//
//  OrderDetailCardlessView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/9.
//

import LeoKit
import SwiftUI

/// 詳情中的無卡折抵與補款明細卡片
struct OrderDetailCardlessView: View {

    // MARK: - Properties

    /// 目前的動態字級，無障礙字級時名稱與金額上下排列
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 目前選用的語系
    @Environment(\.locale) private var locale

    /// 無卡折抵與補款
    let cardless: OrderDetailCardless

    // MARK: - Body

    /// 畫面骨架，內容由下方的具名區段組成
    var body: some View {
        adjustmentsCard
    }
}

// MARK: - Private Views

private extension OrderDetailCardlessView {

    /// 無卡明細卡片，由父層在有折抵或補款金額時顯示
    var adjustmentsCard: some View {
        LKCard {
            VStack(alignment: .leading, spacing: LKSpacing.spacing8) {
                Text("orders.detail.label.cardlessDetails")
                    .font(LKFont.footnote.weight(.semibold))
                    .foregroundStyle(LKColor.textSecondary)
                    .textCase(.uppercase)

                rowLayout {
                    Text("orders.detail.label.cardlessDeduction")
                        .font(LKFont.subhead)
                        .foregroundStyle(LKColor.textPrimary)

                    if !dynamicTypeSize.isAccessibilitySize {
                        Spacer()
                    }

                    Text(
                        OptionalPlaceholderFormatStyle(
                            LeadingMinusFormatStyle(.twd(locale: locale))
                        )
                        .format(cardless.deductionAmount)
                    )
                    .font(LKFont.subhead.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(LKColor.dangerInk)
                    .blSingleLineAmount()
                }
                .accessibilityElement(children: .combine)

                rowLayout {
                    Text("orders.detail.label.cardlessTopup")
                        .font(LKFont.subhead)
                        .foregroundStyle(LKColor.textPrimary)

                    if !dynamicTypeSize.isAccessibilitySize {
                        Spacer()
                    }

                    Text(
                        OptionalPlaceholderFormatStyle(
                            .twd(locale: locale).sign(strategy: .always(showZero: true))
                        )
                        .format(cardless.supplementAmount)
                    )
                    .font(LKFont.subhead.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(LKColor.successInk)
                    .blSingleLineAmount()
                }
                .accessibilityElement(children: .combine)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Private Method

private extension OrderDetailCardlessView {

    /// 名稱與金額的排列：一般字級左右並排，輔助使用的字級上下排列
    var rowLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing4))
            : AnyLayout(HStackLayout())
    }
}

// MARK: - Preview

#Preview("詳情中的無卡折抵與補款明細卡片") {
    OrderDetailCardlessView(
        cardless: OrderDetailCardless(deductionAmount: 300, supplementAmount: 120)
    )
}
