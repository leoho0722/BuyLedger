//
//  CampaignLabeledContentStyle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import LeoKit
import SwiftUI

/// 開團詳情的標籤與值：一般字級沿用系統排列，輔助使用的字級改為上下排列
struct CampaignLabeledContentStyle: LabeledContentStyle {

    // MARK: - Properties

    /// 值是否為金額等數值，是時在輔助使用的字級固定單行並允許縮小
    var keepsValueOnOneLine = false

    // MARK: - Internal Method

    /// 建立標籤與值的排列
    ///
    /// - Parameter configuration: 系統提供的標籤與值
    /// - Returns: 依動態字級排列的內容
    func makeBody(configuration: Configuration) -> some View {
        Row(configuration: configuration, keepsValueOnOneLine: keepsValueOnOneLine)
    }
}

// MARK: - Nested Types

private extension CampaignLabeledContentStyle {

    /// 依動態字級決定排列的一列
    struct Row: View {

        /// 目前使用的動態字級大小
        @Environment(\.dynamicTypeSize) private var dynamicTypeSize

        /// 系統提供的標籤與值
        let configuration: LabeledContentStyleConfiguration

        /// 值是否固定單行
        let keepsValueOnOneLine: Bool

        /// 一般字級用系統排列，輔助使用的字級上下排列
        var body: some View {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: LKSpacing.spacing4) {
                    configuration.label

                    value
                        .foregroundStyle(LKColor.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                // 上下排列只改外觀，朗讀仍用系統的標籤與值
                .accessibilityRepresentation {
                    systemRow
                }
            } else {
                systemRow
            }
        }

        /// 上下排列時的值，金額固定單行，其他文字維持換行
        @ViewBuilder
        private var value: some View {
            if keepsValueOnOneLine {
                configuration.content
                    .blSingleLineAmount()
            } else {
                configuration.content
            }
        }

        /// 系統預設樣式的標籤與值
        private var systemRow: some View {
            LabeledContent(configuration)
                .labeledContentStyle(.automatic)
        }
    }
}
