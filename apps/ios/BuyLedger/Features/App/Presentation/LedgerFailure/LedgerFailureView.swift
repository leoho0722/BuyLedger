//
//  LedgerFailureView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2027/1/2.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 帳本不能使用時的畫面：說明原因，再依序列出可以做的事，不會改變帳本的在前
struct LedgerFailureView: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 目前的字級，輔助字級時按鈕改用圓角矩形
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// 隨 Dynamic Type 文字大小縮放的圖示大小
    @ScaledMetric private var iconSize: CGFloat = LKSize.controlHMd

    /// 使用者要求執行處置的次數；再次失敗而說明相同時，靠它再朗讀一次
    @State private var executionCount = 0

    /// 不能使用的原因與可以選的處置
    let viewState: LedgerFailureViewState

    /// 把使用者的操作交給 App 層級的共用 Store
    let send: @MainActor (_ intent: any SharedPresentation.session.AppSessionIntent) -> Void

    // MARK: - Body

    /// 畫面的骨架：內容置中並限寬 520，放不下時可以捲動，確認以 alert 呈現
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
        .accessibilityIdentifier(BLAccessibilityID.LaunchBlock.root)
        .alert(Text(viewState.confirmationTitle), isPresented: isConfirmationPresented) {
            Button(role: .destructive) {
                execute(AppSessionIntent.ResolutionConfirmed.shared)
            } label: {
                Text(viewState.confirmationActionTitle)
            }

            Button("common.action.cancel", role: .cancel) {}
        } message: {
            Text(viewState.confirmationMessage)
        }
        .task(id: announcement) {
            await postAnnouncement()
        }
    }
}

// MARK: - Private Views

private extension LedgerFailureView {

    /// 圖示、標題、說明與可以選的處置
    var content: some View {
        VStack(spacing: LKSpacing.spacing24) {
            Image(systemName: viewState.reason.iconName)
                .font(.system(size: iconSize))
                .foregroundStyle(LKColor.warning)
                .accessibilityHidden(true)

            Text(viewState.reason.title)
                .font(LKFont.title2.weight(.bold))
                .foregroundStyle(LKColor.textPrimary)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)

            explanation

            if let failureMessage = viewState.failureMessage {
                Text(failureMessage)
                    .font(LKFont.footnote)
                    .foregroundStyle(LKColor.dangerInk)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier(BLAccessibilityID.LaunchBlock.failedMessage)
            }

            VStack(spacing: LKSpacing.spacing12) {
                ForEach(viewState.actions, id: \.self) { action in
                    actionButton(action)
                }
            }
            .controlSize(.large)
            // 文字換成多行時，膠囊形的圓角會貼到第一行與最後一行
            .buttonBorderShape(dynamicTypeSize.isAccessibilitySize ? .roundedRectangle : .automatic)
            .disabled(viewState.isResolving)
        }
    }

    /// 發生了什麼事；可以移開帳本時，說明原本的檔案會留著
    var explanation: some View {
        VStack(spacing: LKSpacing.spacing12) {
            Text(viewState.reason.message)

            if viewState.actions.contains(.moveAside) {
                Text("launch.block.message.originalFilesKept")
                    .font(LKFont.footnote)
                    .foregroundStyle(LKColor.textSecondary)
            }
        }
        .foregroundStyle(LKColor.textPrimary)
        .multilineTextAlignment(.center)
    }

    /// 一個處置的按鈕；重試不會改變帳本，以強調樣式呈現
    ///
    /// - Parameter action: 按下後要執行的處置
    /// - Returns: 處置按鈕
    @ViewBuilder
    func actionButton(_ action: LedgerFailureViewState.Action) -> some View {
        let selection = AppSessionIntent.ResolutionSelected(code: action.code)
        switch action {
        case .retry:
            Button {
                execute(selection)
            } label: {
                Text("common.action.button.retry")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier(BLAccessibilityID.LaunchBlock.retryButton)

        case .moveAside:
            Button(role: .destructive) {
                send(selection)
            } label: {
                Text("launch.block.button.moveAside")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier(BLAccessibilityID.LaunchBlock.moveAsideButton)

        case .startEmpty:
            Button(role: .destructive) {
                send(selection)
            } label: {
                Text("launch.block.button.startEmpty")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier(BLAccessibilityID.LaunchBlock.startEmptyButton)
        }
    }
}

// MARK: - Nested Types

private extension LedgerFailureView {

    /// App 層級共用 Store 收到的意圖
    typealias AppSessionIntent = SharedPresentation.session.AppSessionIntent

    /// 要朗讀的失敗說明與第幾次執行，任何一項改變都重新朗讀
    struct Announcement: Equatable {

        /// 使用者要求執行處置的次數
        let executionCount: Int

        /// 依 App 語言解析的失敗說明，沒有時為 `nil`
        let message: String?
    }
}

// MARK: - Computed Properties

private extension LedgerFailureView {

    /// 目前要朗讀的內容
    var announcement: Announcement {
        Announcement(
            executionCount: executionCount,
            message: viewState.failureMessage.map(AppLanguage(locale: locale).resolve)
        )
    }

    /// 確認視窗的呈現綁定；關閉時送出取消，已經確認時共用 Store 沒有在詢問，不會有影響
    var isConfirmationPresented: Binding<Bool> {
        Binding {
            viewState.isConfirming
        } set: { isPresented in
            guard !isPresented else {
                return
            }

            send(AppSessionIntent.ConfirmationCancelled.shared)
        }
    }
}

// MARK: - Private Method

private extension LedgerFailureView {

    /// 送出會開始執行處置的意圖
    ///
    /// - Parameter intent: 要送出的意圖
    func execute(_ intent: any SharedPresentation.session.AppSessionIntent) {
        executionCount += 1
        send(intent)
    }

    /// 朗讀失敗說明；先稍等，處置開始執行時會取消，才不會在按下按鈕時又讀一次上次的說明
    func postAnnouncement() async {
        guard let message = announcement.message else {
            return
        }

        do {
            try await Task.sleep(for: .milliseconds(300))
        } catch {
            return
        }
        BLScreenReaderAnnouncement(message: message).post()
    }
}

// MARK: - Preview

#if DEBUG

#Preview("這次打不開") {
    LedgerFailureView(
        viewState: LedgerFailureViewState(reason: .unreadable, actions: [.retry, .moveAside]),
        send: { _ in }
    )
}

#Preview("移開沒有完成") {
    LedgerFailureView(
        viewState: LedgerFailureViewState(
            reason: .damaged,
            actions: [.retry, .moveAside],
            hasUnfinishedMove: true,
            hasFailedResolution: true
        ),
        send: { _ in }
    )
}

#Preview("找不到帳本") {
    LedgerFailureView(
        viewState: LedgerFailureViewState(reason: .missing, actions: [.startEmpty]),
        send: { _ in }
    )
}

#Preview("無法建立帳本") {
    LedgerFailureView(
        viewState: LedgerFailureViewState(reason: .notCreated, actions: [.retry]),
        send: { _ in }
    )
}

#endif
