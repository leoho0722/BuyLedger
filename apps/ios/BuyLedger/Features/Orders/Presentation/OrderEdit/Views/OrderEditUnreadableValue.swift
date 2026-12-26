//
//  OrderEditUnreadableValue.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import SwiftUI

/// 數值讀不懂時代替輸入欄的「—」，不能編輯
struct OrderEditUnreadableValue: View {

    // MARK: - Properties

    /// 欄位名稱，當作無障礙名稱
    let label: Text

    // MARK: - Body

    /// 沒有值的符號
    var body: some View {
        Text(verbatim: placeholder)
            .accessibilityLabel(label)
            .accessibilityValue(Text(verbatim: placeholder))
    }
}

// MARK: - Private Method

private extension OrderEditUnreadableValue {

    /// 沒有值時的符號
    var placeholder: String {
        OptionalPlaceholderFormatStyle(Decimal.FormatStyle.number).format(nil)
    }
}

// MARK: - Preview

#Preview {
    OrderEditUnreadableValue(label: Text("orders.edit.label.unitPrice"))
}
