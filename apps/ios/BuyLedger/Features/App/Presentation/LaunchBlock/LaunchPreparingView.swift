//
//  LaunchPreparingView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import SwiftUI

/// 主內容出現之前更新資料時顯示的畫面
struct LaunchPreparingView: View {

    // MARK: - Body

    /// 置中的進度與說明，放不下時可以捲動，背景鋪滿整個畫面
    var body: some View {
        ScrollView {
            content
                .padding(BLSpacing.section)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .scrollBounceBehavior(.basedOnSize)
        .background(.blPlainBackground)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(BLAccessibilityID.LaunchPreparing.root)
    }
}

// MARK: - Private Views

private extension LaunchPreparingView {

    /// 進度指示器、標題與說明
    var content: some View {
        VStack(spacing: BLSpacing.large) {
            ProgressView()
                .controlSize(.large)

            Text("launch.preparing.label.title")
                .blTextStyle(.title2)

            Text("launch.preparing.message.keepOpen")
                .foregroundStyle(.blSecondaryLabel)
        }
        .multilineTextAlignment(.center)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Preview

#Preview {
    LaunchPreparingView()
}
