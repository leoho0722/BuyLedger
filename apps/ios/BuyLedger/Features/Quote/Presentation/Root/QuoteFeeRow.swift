//
//  QuoteFeeRow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/16.
//

import SwiftUI

/// 報價試算費用清單的一列：費用名稱、數值輸入框、單位與刪除鈕
struct QuoteFeeRow: View {

    // MARK: - Properties

    /// Dynamic Type 尺寸，無障礙字級時刪除鈕改排在數值輸入列之下
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// 費用數值的雙向繫結，由宿主讀目前狀態；比例費用是百分比，固定金額是新台幣金額
    @Binding var value: Decimal

    /// 這一列呈現的費用
    let entry: OrderFeeEntry

    /// 數值欄位的鍵盤焦點，由宿主畫面持有
    let focus: FocusState<QuoteFeature.State.Field?>.Binding

    /// 使用者點擊刪除鈕時呼叫
    let onDelete: () -> Void

    // MARK: - Body

    /// 費用名稱與數值輸入列，右側是刪除鈕
    var body: some View {
        layout {
            QuoteNumberFieldRow(
                value: $value,
                field: .feeValue(name: entry.name),
                focus: focus,
                identifier: BLAccessibilityID.Quote.feeValueField(entry.name),
                label: .verbatim(entry.name),
                precision: precision,
                unit: unit
            )

            deleteButton
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(BLAccessibilityID.Quote.feeRow(entry.name))
    }
}

// MARK: - Private Views

private extension QuoteFeeRow {

    /// 刪除這筆費用的按鈕，名稱是使用者資料，以無障礙值讀出
    var deleteButton: some View {
        Button(role: .destructive, action: onDelete) {
            Image(systemName: "minus.circle")
                .foregroundStyle(.blRed)
                .frame(minWidth: BLHitTarget.minimum, minHeight: BLHitTarget.minimum)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("common.action.button.delete"))
        .accessibilityValue(Text(verbatim: entry.name))
        .accessibilityIdentifier(BLAccessibilityID.Quote.feeDeleteButton(entry.name))
    }
}

// MARK: - Private Method

private extension QuoteFeeRow {

    /// 比例費用固定兩位小數，固定金額最多兩位小數
    var precision: QuoteNumberFieldRow.Precision {
        switch entry.calculation {
        case .rate:
            .exactlyTwoDecimals

        case .fixedAmount:
            .upToTwoDecimals
        }
    }

    /// 比例費用的單位是百分比符號，固定金額的單位是新台幣代碼
    var unit: QuoteNumberFieldRow.Caption {
        switch entry.calculation {
        case .rate:
            .verbatim("%")

        case .fixedAmount:
            .verbatim("TWD")
        }
    }

    /// 一般字級時數值輸入列與刪除鈕橫排，無障礙字級時上下堆疊
    var layout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .trailing, spacing: BLSpacing.extraSmall))
            : AnyLayout(HStackLayout(spacing: BLSpacing.small))
    }
}

// MARK: - Preview

#Preview("費用列") {
    @Previewable @FocusState var focusedField: QuoteFeature.State.Field?

    VStack(spacing: BLSpacing.medium) {
        QuoteFeeRow(
            value: .constant(2.75),
            entry: OrderFeeEntry(
                name: "金流手續費",
                calculation: .rate,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: 0.0275,
                origin: .paymentMethod
            ),
            focus: $focusedField,
            onDelete: {
            }
        )

        QuoteFeeRow(
            value: .constant(30),
            entry: OrderFeeEntry(
                name: "包材費",
                calculation: .fixedAmount,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                value: 30,
                origin: .other
            ),
            focus: $focusedField,
            onDelete: {
            }
        )
    }
    .padding()
}
