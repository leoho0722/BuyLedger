//
//  AppLockView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/7/31.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// App 鎖定時顯示的阻斷畫面
struct AppLockView: View {

    // MARK: - Properties

    /// 隨 Dynamic Type 文字大小縮放的鎖頭圖示大小
    @ScaledMetric private var iconSize: CGFloat = LKSize.controlHMd

    /// 辨識類型與驗證狀態
    let viewState: AppLockViewState

    /// 把使用者的操作交給 App 層級的共用 Store
    let send: @MainActor (_ intent: any SharedPresentation.session.AppSessionIntent) -> Void

    // MARK: - Body

    /// 鎖定畫面的骨架：內容置中並限寬 520，放不下時可以捲動，背景鋪滿整個畫面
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
        .accessibilityIdentifier(BLAccessibilityID.AppLock.root)
    }
}

// MARK: - Private Views

private extension AppLockView {

    /// App 鎖定畫面的內容
    @ViewBuilder
    var content: some View {
        VStack(spacing: LKSpacing.spacing20) {
            Image(systemName: "lock.fill")
                .font(.system(size: iconSize))
                .foregroundStyle(LKColor.textSecondary)

            Text("settings.preference.label.appLocked")
                .font(LKFont.title2.weight(.bold))
                .foregroundStyle(LKColor.textPrimary)
                .multilineTextAlignment(.center)

            Text(message)
                .foregroundStyle(LKColor.textPrimary)
                .multilineTextAlignment(.center)

            if viewState.hasFailedAuthentication, !viewState.isScreenLockMissing {
                failedMessage
            }

            retryButton
        }
    }

    /// 驗證失敗時顯示的訊息
    var failedMessage: some View {
        Text("settings.preference.message.authenticationCompletedPlease")
            .font(LKFont.footnote)
            .foregroundStyle(LKColor.dangerInk)
            .multilineTextAlignment(.center)
            .accessibilityIdentifier(BLAccessibilityID.AppLock.failedMessage)
    }

    /// 重新驗證按鈕
    var retryButton: some View {
        Button(viewState.biometryKind.unlockTitle) {
            send(SharedPresentation.session.AppSessionIntent.UnlockRequested.shared)
        }
        .buttonStyle(.borderedProminent)
        .disabled(viewState.isAuthenticating)
        .accessibilityIdentifier(BLAccessibilityID.AppLock.retryButton)
    }
}

// MARK: - Computed Properties

private extension AppLockView {

    /// 怎麼解鎖的說明；裝置沒有設定密碼時請使用者先設定
    var message: LocalizedStringResource {
        viewState.isScreenLockMissing
            ? "settings.preference.message.screenLockRequired"
            : "settings.preference.message.completeAuthenticationContinue"
    }
}

// MARK: - Preview

#Preview("Face ID 鎖定") {
    AppLockView(
        viewState: AppLockViewState(biometryKind: .faceID),
        send: { _ in }
    )
}

#Preview("Touch ID 鎖定") {
    AppLockView(
        viewState: AppLockViewState(biometryKind: .touchID),
        send: { _ in }
    )
}

#Preview("裝置密碼鎖定") {
    AppLockView(
        viewState: AppLockViewState(biometryKind: .unavailable),
        send: { _ in }
    )
}

#Preview("驗證失敗") {
    AppLockView(
        viewState: AppLockViewState(biometryKind: .faceID, hasFailedAuthentication: true),
        send: { _ in }
    )
}

#Preview("裝置沒有設定密碼") {
    AppLockView(
        viewState: AppLockViewState(
            biometryKind: .unavailable,
            hasFailedAuthentication: true,
            isScreenLockMissing: true
        ),
        send: { _ in }
    )
}
