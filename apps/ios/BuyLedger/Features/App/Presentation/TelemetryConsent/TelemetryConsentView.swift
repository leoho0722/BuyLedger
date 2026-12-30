//
//  TelemetryConsentView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/27.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 還沒選擇要不要收集紀錄時，在主內容之前顯示的同意頁；全新安裝與升級的使用者都會看到一次
struct TelemetryConsentView: View {

    // MARK: - Properties

    /// 目前套用的 locale，決定隱私權政策開到哪一種語言
    @Environment(\.locale) private var locale

    /// 隨 Dynamic Type 文字大小縮放的圖示大小
    @ScaledMetric private var iconSize: CGFloat = LKSize.controlHMd

    /// 把使用者的選擇交給 App 層級的共用 Store
    let send: @MainActor (_ intent: any SharedPresentation.session.AppSessionIntent) -> Void

    // MARK: - Body

    /// 同意頁的骨架：內容置中並限寬 520，放不下時可以捲動，背景鋪滿整個畫面
    var body: some View {
        ScrollView {
            content
                .padding(LKSpacing.spacing32)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .scrollBounceBehavior(.basedOnSize)
        .background(LKColor.bgCanvas)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(BLAccessibilityID.TelemetryConsent.root)
    }
}

// MARK: - Private Views

private extension TelemetryConsentView {

    /// 標題、說明與兩個選擇
    var content: some View {
        VStack(spacing: LKSpacing.spacing32) {
            VStack(spacing: LKSpacing.spacing20) {
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: iconSize))
                    .foregroundStyle(LKColor.textSecondary)
                    .accessibilityHidden(true)

                Text("launch.onboarding.label.title")
                    .font(LKFont.title2.weight(.bold))
                    .foregroundStyle(LKColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
            }

            explanation

            choices
        }
    }

    /// 收集什麼、不含什麼、可以不同意，以及完整的隱私權政策
    var explanation: some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing12) {
            Text("launch.onboarding.message.purpose")

            Text("launch.onboarding.message.notIncluded")

            Text("launch.onboarding.message.optional")

            Link(destination: AppLanguage(locale: locale).privacyPolicyURL) {
                Text("settings.preference.label.privacyPolicy")
                    .foregroundStyle(LKColor.textLink)
                    .frame(minHeight: BLHitTarget.minimum)
                    .contentShape(.rect)
            }
            .accessibilityIdentifier(BLAccessibilityID.TelemetryConsent.privacyPolicyLink)
        }
        .foregroundStyle(LKColor.textPrimary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 兩個選擇，大小與樣式相同，不引導使用者選哪一個
    var choices: some View {
        VStack(spacing: LKSpacing.spacing12) {
            choiceButton("launch.onboarding.button.allow", isAllowed: true)
                .accessibilityIdentifier(BLAccessibilityID.TelemetryConsent.allowButton)

            choiceButton("launch.onboarding.button.decline", isAllowed: false)
                .accessibilityIdentifier(BLAccessibilityID.TelemetryConsent.declineButton)
        }
    }

    /// 一個選擇的按鈕
    ///
    /// - Parameters:
    ///   - title: 按鈕的文字
    ///   - isAllowed: 點選後是不是同意
    /// - Returns: 佔滿可用寬度的按鈕
    func choiceButton(_ title: LocalizedStringResource, isAllowed: Bool) -> some View {
        Button {
            send(
                SharedPresentation.session.AppSessionIntent.TelemetryConsentChosen(
                    isAllowed: isAllowed
                )
            )
        } label: {
            Text(title)
        }
        .buttonStyle(.lk(.secondary, size: .large, fullWidth: true))
    }
}

// MARK: - Preview

#Preview("同意頁") {
    TelemetryConsentView(send: { _ in })
}

#Preview("同意頁 (英文)") {
    TelemetryConsentView(send: { _ in })
        .environment(\.locale, AppLanguage.english.locale)
}
