//
//  CampaignEditProblemSection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import LeoKit
import SwiftUI

/// 開團表單裡說明沒有存成功原因的區段；內容已在別處修改時附上載入最新內容的按鈕
struct CampaignEditProblemSection: View {

    // MARK: - Properties

    /// 沒有存成功的原因
    let problem: CampaignFormProblem

    /// 載入最新內容的處理；這時不能載入時為 `nil`，不顯示按鈕
    let onLoadLatest: (() -> Void)?

    // MARK: - Body

    /// 紅色的原因文字與載入最新內容的按鈕
    var body: some View {
        Section {
            Text(problem.message)
                .foregroundStyle(LKColor.dangerInk)
                .accessibilityIdentifier(BLAccessibilityID.CampaignEdit.problemMessage)
                .id(BLFormProblemNotice.Row.problem)

            if let onLoadLatest {
                Button("common.general.label.loadLatestContent", action: onLoadLatest)
                    .accessibilityIdentifier(BLAccessibilityID.CampaignEdit.loadLatestButton)
            }
        }
    }
}

// MARK: - Preview

#Preview("開團表單的原因") {
    Form {
        CampaignEditProblemSection(problem: .saveFailed, onLoadLatest: nil)

        CampaignEditProblemSection(problem: .changedElsewhere, onLoadLatest: {})

        CampaignEditProblemSection(problem: .removedElsewhere, onLoadLatest: nil)
    }
}
