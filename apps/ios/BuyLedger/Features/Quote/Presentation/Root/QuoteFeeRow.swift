//
//  QuoteFeeRow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/16.
//

import LeoKit
import SwiftUI

/// 報價試算費用清單的一列：費用名稱、數值輸入框、單位與刪除鈕
struct QuoteFeeRow: View {

    // MARK: - Properties

    /// Dynamic Type 尺寸，無障礙字級時刪除鈕改排在數值輸入列之下
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// 費用數值的雙向繫結，由宿主讀目前狀態；數值讀不懂時為 `nil`
    let value: Binding<Decimal>?

    /// 這一列呈現的費用
    let fee: QuoteFeeItem

    /// 數值欄位的鍵盤焦點，由宿主畫面持有
    let focus: FocusState<QuoteViewState.FocusedField?>.Binding

    /// 使用者點擊刪除鈕時呼叫
    let onDelete: () -> Void

    // MARK: - Body

    /// 費用名稱與數值輸入列，右側是刪除鈕
    var body: some View {
        layout {
            QuoteNumberFieldRow(
                value: value,
                field: .feeValue(name: fee.name),
                focus: focus,
                identifier: BLAccessibilityID.Quote.feeValueField(fee.name),
                label: .verbatim(fee.name),
                precision: precision,
                unit: unit
            )

            deleteButton
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(BLAccessibilityID.Quote.feeRow(fee.name))
    }
}

// MARK: - Private Views

private extension QuoteFeeRow {

    /// 刪除這筆費用的按鈕，名稱是使用者資料，以無障礙值讀出
    var deleteButton: some View {
        Button(role: .destructive, action: onDelete) {
            Image(systemName: "minus.circle")
                .foregroundStyle(LKColor.danger)
                .frame(minWidth: LKSize.tapMinIos, minHeight: LKSize.tapMinIos)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("common.action.button.delete"))
        .accessibilityValue(Text(verbatim: fee.name))
        .accessibilityIdentifier(BLAccessibilityID.Quote.feeDeleteButton(fee.name))
    }
}

// MARK: - Private Method

private extension QuoteFeeRow {

    /// 比例費用固定兩位小數，固定金額最多兩位小數
    var precision: QuoteNumberFieldRow.Precision {
        switch fee.calculation {
        case .rate:
            .exactlyTwoDecimals

        case .fixedAmount:
            .upToTwoDecimals
        }
    }

    /// 比例費用的單位是百分比符號，固定金額的單位是新台幣代碼
    var unit: QuoteNumberFieldRow.Caption {
        switch fee.calculation {
        case .rate:
            .verbatim("%")

        case .fixedAmount:
            .verbatim("TWD")
        }
    }

    /// 一般字級時數值輸入列與刪除鈕橫排，無障礙字級時上下堆疊
    var layout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .trailing, spacing: LKSpacing.spacing4))
            : AnyLayout(HStackLayout(spacing: LKSpacing.spacing8))
    }
}

// MARK: - Preview

#Preview("費用列") {
    @Previewable @FocusState var focusedField: QuoteViewState.FocusedField?

    VStack(spacing: LKSpacing.spacing12) {
        QuoteFeeRow(
            value: .constant(2.75),
            fee: QuoteFeeItem(name: "金流手續費", calculation: .rate, value: 2.75),
            focus: $focusedField,
            onDelete: {
            }
        )

        QuoteFeeRow(
            value: .constant(30),
            fee: QuoteFeeItem(name: "包材費", calculation: .fixedAmount, value: 30),
            focus: $focusedField,
            onDelete: {
            }
        )
    }
    .padding()
}
