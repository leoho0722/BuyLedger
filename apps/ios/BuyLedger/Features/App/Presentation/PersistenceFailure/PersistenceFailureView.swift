//
//  PersistenceFailureView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/7/26.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 持久層失敗時顯示的阻斷畫面
struct PersistenceFailureView: View {

    // MARK: - Properties

    /// 隨 Dynamic Type 文字大小縮放的圖示大小
    @ScaledMetric private var iconSize: CGFloat = LKSize.controlHMd

    /// 復原階段、失敗原因，以及是否正在詢問要不要復原
    let viewState: PersistenceFailureViewState

    /// 把使用者的操作交給 App 層級的共用 Store
    let send: @MainActor (_ intent: any SharedPresentation.session.AppSessionIntent) -> Void

    // MARK: - Body

    /// 持久層阻斷畫面的骨架：內容置中並限寬 520，放不下時可以捲動，復原確認以 alert 呈現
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
        .accessibilityIdentifier(BLAccessibilityID.PersistenceFailure.root)
        .alert(
            "common.general.label.continueBlankDatabase",
            isPresented: isConfirmationPresented
        ) {
            confirmationButtons
        } message: {
            Text("common.general.message.movesDataCannot")
        }
    }
}

// MARK: - Private Views

private extension PersistenceFailureView {

    /// 阻斷畫面的內容：圖示、標題，以及依復原階段切換的說明
    @ViewBuilder
    var content: some View {
        VStack(spacing: LKSpacing.spacing20) {
            Image(systemName: iconName)
                .font(.system(size: iconSize))
                .foregroundStyle(viewState.phase == .blocked ? LKColor.danger : LKColor.success)

            Text(
                viewState.phase == .blocked
                    ? "common.general.label.unableOpenData"
                    : "common.general.label.backupKept"
            )
            .font(LKFont.title2.weight(.bold))
            .foregroundStyle(LKColor.textPrimary)
            .multilineTextAlignment(.center)

            if viewState.phase == .blocked {
                blockedDetail
            } else {
                Text("common.general.message.closeReopenApp")
                    .foregroundStyle(LKColor.textPrimary)
                    .multilineTextAlignment(.center)
            }
        }
    }

    /// 尚未復原時的說明、失敗原因與復原入口
    @ViewBuilder
    var blockedDetail: some View {
        Text("common.general.message.ledgerDataCannot")
            .foregroundStyle(LKColor.textPrimary)
            .multilineTextAlignment(.center)

        if let recoveryFailureReason = viewState.recoveryFailureReason {
            Text(recoveryFailureReason)
                .font(LKFont.footnote)
                .foregroundStyle(LKColor.dangerInk)
                .multilineTextAlignment(.center)
        }

        Button("common.general.label.continueBlankDatabase", role: .destructive) {
            send(
                AppSessionIntent.ResolutionSelected(
                    code: LaunchSelection.resolution(.recoverLegacyStore).code
                )
            )
        }
        .buttonStyle(.borderedProminent)
        .accessibilityIdentifier(BLAccessibilityID.PersistenceFailure.recoveryButton)
    }

    /// 確認視窗的執行與取消按鈕；關閉由 `isConfirmationPresented` 送出
    @ViewBuilder
    var confirmationButtons: some View {
        Button("common.general.label.keepBackupContinue", role: .destructive) {
            send(AppSessionIntent.ResolutionConfirmed.shared)
        }

        Button("common.action.cancel", role: .cancel) {
            cancelRecovery()
        }
    }
}

// MARK: - Nested Types

private extension PersistenceFailureView {

    /// App 層級共用 Store 收到的意圖
    typealias AppSessionIntent = SharedPresentation.session.AppSessionIntent
}

// MARK: - Computed Properties

private extension PersistenceFailureView {

    /// 依復原階段顯示阻斷或備份完成的圖示
    var iconName: String {
        if viewState.phase == .blocked {
            return "externaldrive.badge.exclamationmark"
        }
        return "externaldrive.badge.checkmark"
    }

    /// 確認視窗的呈現綁定；關閉時送出取消，已經確認時共用 Store 沒有在詢問，不會有影響
    var isConfirmationPresented: Binding<Bool> {
        Binding {
            viewState.isConfirmingRecovery
        } set: { isPresented in
            guard !isPresented else {
                return
            }
            send(AppSessionIntent.ConfirmationDismissed.shared)
        }
    }
}

// MARK: - Private Method

private extension PersistenceFailureView {

    /// 不復原；從阻擋畫面進來而且失敗過時，另外要求回到原本的選擇，其他情況關閉確認就會回去
    func cancelRecovery() {
        send(AppSessionIntent.ConfirmationDismissed.shared)
        guard viewState.returnsToBlockOnCancel else {
            return
        }
        send(
            AppSessionIntent.ResolutionSelected(code: LaunchSelection.recoveryCancellation.code)
        )
    }
}

// MARK: - Preview

#Preview("common.general.label.unableOpenData") {
    PersistenceFailureView(
        viewState: PersistenceFailureViewState(),
        send: { _ in }
    )
}

#Preview("common.general.label.backupKept") {
    PersistenceFailureView(
        viewState: PersistenceFailureViewState(phase: .relaunchRequired),
        send: { _ in }
    )
}

#Preview("復原失敗") {
    PersistenceFailureView(
        viewState: PersistenceFailureViewState(
            recoveryFailureReason: "磁碟空間不足，無法搬移備份"
        ),
        send: { _ in }
    )
}
