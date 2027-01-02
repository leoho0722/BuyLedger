//
//  MigrationStatisticRow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import SwiftUI

/// 狀態頁的一項統計：名稱與內容合併朗讀
struct MigrationStatisticRow: View {

    // MARK: - Properties

    /// 統計的名稱
    let title: LocalizedStringResource

    /// 已經格式化的內容，沒有值時為「—」
    let value: String

    // MARK: - Body

    /// 名稱在前，內容在後
    var body: some View {
        LabeledContent {
            Text(verbatim: value)
        } label: {
            Text(title)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(verbatim: value))
    }
}

// MARK: - Preview

#Preview {
    List {
        MigrationStatisticRow(title: "settings.migration.label.completionTime", value: "—")
    }
}
