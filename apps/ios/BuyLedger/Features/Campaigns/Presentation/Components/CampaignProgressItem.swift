//
//  CampaignProgressItem.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import LeoKit
import SwiftUI

/// 開團的一項進度：名稱、目前值與進度條，整項合併朗讀
///
/// - Note: 到貨與收款靠顏色分辨，進度條沿用 App 色盤與樣式，文字與間距使用 LeoKit
struct CampaignProgressItem: View {

    // MARK: - Properties

    /// 目前使用的動態字級大小
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// 進度的名稱
    let title: LocalizedStringResource

    /// 名稱右側原樣顯示的目前值
    let trailingText: String

    /// 完成比例，超出 `0...1` 時只畫到邊界
    let value: Double

    /// 分辨進度種類的色彩；`nil` 使用主強調色
    var tint: Color?

    // MARK: - Body

    /// 上方是名稱與目前值，下方是進度條
    var body: some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing4) {
            header

            progressBar
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Private Views

private extension CampaignProgressItem {

    /// 名稱與目前值
    var header: some View {
        headerLayout {
            Text(title)
                .font(LKFont.labelSm)
                .foregroundStyle(LKColor.textPrimary)

            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: LKSpacing.spacing0)
            }

            Text(trailingText)
                .font(LKFont.caption)
                .foregroundStyle(LKColor.textSecondary)
                .monospacedDigit()
                .blSingleLineAmount()
                // 名稱太長時由名稱換行，目前值維持原本的大小
                .layoutPriority(1)
        }
    }

    /// 以水平進度條顯示完成比例
    var progressBar: some View {
        ProgressView(value: min(max(value, 0), 1))
            .progressViewStyle(BLProgressViewStyle(tint: tint, track: LKColor.bgInset))
    }
}

// MARK: - Private Method

private extension CampaignProgressItem {

    /// 名稱與目前值的排列：一般字級左右並排，輔助使用的字級上下排列
    var headerLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing4))
            : AnyLayout(HStackLayout(spacing: LKSpacing.spacing8))
    }
}
