//
//  MigrationIssueRow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import LeoKit
import SwiftUI

/// 狀態頁的一筆遷移問題：說明、有問題的紀錄種類與編號，以及欄位或操作的名稱
struct MigrationIssueRow: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 要顯示的問題
    let issue: MigrationIssue

    // MARK: - Body

    /// 說明在上，紀錄種類、編號與名稱在下
    var body: some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing4) {
            Text(title)

            secondaryText(targetDescription)

            secondaryText(detailDescription)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Private Views

private extension MigrationIssueRow {

    /// 說明下方的一行小字，沒有內容時不顯示
    ///
    /// - Parameter text: 要顯示的文字
    /// - Returns: 次要色的小字
    @ViewBuilder
    func secondaryText(_ text: String) -> some View {
        if !text.isEmpty {
            Text(verbatim: text)
                .font(LKFont.footnote)
                .foregroundStyle(LKColor.textSecondary)
        }
    }
}

// MARK: - Computed Properties

private extension MigrationIssueRow {

    /// 問題的種類，不認得代碼時為 `nil`
    var kind: MigrationIssueKind? {
        MigrationIssueKind(rawValue: issue.code)
    }

    /// 問題說明，不認得代碼時為通用說明
    var title: LocalizedStringResource {
        kind?.title ?? "settings.migration.label.unknownIssue"
    }

    /// 欄位或操作的名稱，這個種類沒有記錄名稱時為空字串
    var detailDescription: String {
        kind?.names(in: issue.detail) ?? ""
    }

    /// 紀錄種類與編號，不認得種類時顯示原始字串
    var targetDescription: String {
        let entity = DatasetEntity(rawValue: issue.entity).map {
            AppLanguage.resolve($0.title, locale: locale)
        }
        return [entity ?? issue.entity, issue.reference]
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }
}

// MARK: - Preview

#Preview {
    List {
        MigrationIssueRow(
            issue: MigrationIssue(
                code: "duplicateOrderID",
                entity: "order",
                reference: "A0001",
                detail: ""
            )
        )
    }
}
