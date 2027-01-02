//
//  OrderEditFeeRateNotice.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import LeoKit
import SwiftUI

/// 比例費用的輸入方式與有效範圍說明，手續費區與其他成本區共用
struct OrderEditFeeRateNotice: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    // MARK: - Body

    /// 區段頁尾的說明文字
    var body: some View {
        Text(message(locale: locale))
            .font(LKFont.footnote)
            .foregroundStyle(LKColor.textSecondary)
    }
}

// MARK: - Internal Method

extension OrderEditFeeRateNotice {

    /// 提供比例輸入說明，數字依 App 語言格式化
    ///
    /// - Parameter locale: App 選定、用於數字呈現的 `locale`
    /// - Returns: 帶有格式化數字參數的說明
    func message(locale: Locale) -> LocalizedStringResource {
        let exampleValue = 1.5.formatted(
            .number.precision(.fractionLength(0...1)).locale(locale)
        )
        let examplePercent = 0.015.formatted(.percentUpToOneFractionDigit(locale: locale))
        let minimumPercent = 0.0.formatted(.percentUpToOneFractionDigit(locale: locale))
        let maximumPercent = 1.0.formatted(.percentUpToOneFractionDigit(locale: locale))

        return LocalizedStringResource(
            "orders.edit.message.feeRateInputNotice",
            defaultValue: "\(exampleValue)\(examplePercent)\(minimumPercent)\(maximumPercent)"
        )
    }
}

// MARK: - Preview

#Preview {
    OrderEditFeeRateNotice()
        .padding()
}
