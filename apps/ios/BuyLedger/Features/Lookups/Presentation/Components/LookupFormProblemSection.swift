//
//  LookupFormProblemSection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import LeoKit
import SwiftUI

/// 表單裡說明沒有存成功原因的區段；內容已在別處修改時附上載入最新內容的按鈕
///
/// - Note: 表單另外套用 `blFormProblemFeedback(_:)`，才會捲到剛出現的原因並讓 VoiceOver 朗讀
struct LookupFormProblemSection: View {

    // MARK: - Properties

    /// 沒有存成功的原因
    let problem: LookupFormProblem

    /// 寫入失敗時顯示的文字，依表單的種類決定
    let saveFailedMessage: LocalizedStringResource

    /// 載入最新內容的處理；不能載入最新內容的表單為 `nil`，不顯示按鈕
    let onLoadLatest: (() -> Void)?

    // MARK: - Body

    /// 紅色的原因文字與載入最新內容的按鈕
    var body: some View {
        Section {
            Text(problem.message(saveFailedMessage: saveFailedMessage))
                .foregroundStyle(LKColor.dangerInk)
                .accessibilityIdentifier(BLAccessibilityID.LookupManagement.formProblemMessage)
                .id(BLFormProblemNotice.Row.problem)

            if problem.canLoadLatest, let onLoadLatest {
                Button("common.general.label.loadLatestContent", action: onLoadLatest)
                    .accessibilityIdentifier(BLAccessibilityID.LookupManagement.loadLatestButton)
            }
        }
    }
}

// MARK: - Preview

#Preview("主檔表單的原因") {
    Form {
        LookupFormProblemSection(
            problem: .saveFailed,
            saveFailedMessage: "orders.lookup.message.itemAdditionFailed",
            onLoadLatest: nil
        )

        LookupFormProblemSection(
            problem: .changedElsewhere,
            saveFailedMessage: "orders.lookup.message.paymentMethodUpdateFailed",
            onLoadLatest: {}
        )

        LookupFormProblemSection(
            problem: .removedElsewhere,
            saveFailedMessage: "orders.lookup.message.itemRenameFailed",
            onLoadLatest: nil
        )
    }
}
