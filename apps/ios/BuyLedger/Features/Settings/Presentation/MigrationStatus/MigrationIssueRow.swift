//
//  MigrationIssueRow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import SwiftUI

/// 狀態頁的一筆遷移問題：說明，以及有問題的紀錄種類與編號
struct MigrationIssueRow: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 要顯示的問題
    let issue: MigrationIssue

    // MARK: - Body

    /// 說明在上，紀錄種類與編號在下
    var body: some View {
        VStack(alignment: .leading, spacing: BLSpacing.extraSmall) {
            Text(title)

            target
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Private Views

private extension MigrationIssueRow {

    /// 有問題的紀錄種類與編號，兩者都沒有時不顯示
    @ViewBuilder
    var target: some View {
        if !targetDescription.isEmpty {
            Text(verbatim: targetDescription)
                .blTextStyle(.footnote)
                .foregroundStyle(.blSecondaryLabel)
        }
    }
}

// MARK: - Computed Properties

private extension MigrationIssueRow {

    /// 問題說明，不認得代碼時為通用說明
    var title: LocalizedStringResource {
        MigrationIssueKind(rawValue: issue.code)?.title ?? "settings.migration.label.unknownIssue"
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
