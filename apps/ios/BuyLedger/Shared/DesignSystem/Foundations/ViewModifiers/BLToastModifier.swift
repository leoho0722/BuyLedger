//
//  BLToastModifier.swift
//  BuyLedger
//
//  Created by Leo Ho on 2027/1/2.
//

import LeoKit
import SwiftUI

/// 在畫面底部短暫顯示成功提示，並讓 VoiceOver 朗讀
private struct BLToastModifier: ViewModifier {

    // MARK: - Properties

    /// 使用者是否偏好減少動態效果
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 這一刻要顯示的提示；沒有時為 `nil`
    let toast: BLToastMessage?

    /// 提示顯示完時執行的動作
    let onShown: @MainActor (_ toast: BLToastMessage) -> Void

    // MARK: - Body

    /// 提示疊在底部，不擋住底下的操作
    ///
    /// - Parameter content: 要顯示提示的畫面
    /// - Returns: 會顯示提示的畫面
    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                toastContent
                    .animation(reduceMotion ? nil : .default, value: toast)
            }
            .task(id: toast) {
                await present()
            }
    }
}

// MARK: - Private Views

private extension BLToastModifier {

    /// 提示的內容，沒有時不佔位置
    @ViewBuilder
    var toastContent: some View {
        if let toast {
            LKToast(
                AppLanguage(locale: locale).resolve(toast.text),
                systemImage: "checkmark.circle"
            )
            .accessibilityIdentifier(toast.accessibilityIdentifier)
            .padding(LKSpacing.spacing16)
            .allowsHitTesting(false)
            .transition(.opacity)
        }
    }
}

// MARK: - Private Method

private extension BLToastModifier {

    /// 朗讀目前的提示，時間到後告知已經顯示完；中途離開畫面或提示被收起時不告知
    func present() async {
        guard let toast else {
            return
        }
        BLScreenReaderAnnouncement(message: AppLanguage(locale: locale).resolve(toast.text)).post()
        do {
            try await Task.sleep(for: .seconds(4))
        } catch {
            return
        }
        onShown(toast)
    }
}

// MARK: - View Extension

extension View {

    /// 在畫面底部短暫顯示成功提示，並讓 VoiceOver 朗讀
    ///
    /// - Parameters:
    ///   - toast: 這一刻要顯示的提示；還有表單、確認框或通知，或沒有提示時為 `nil`
    ///   - onShown: 提示顯示完時執行的動作；沒有顯示完時不執行，再次給同一則會重新顯示
    /// - Returns: 會顯示提示的畫面
    func blToast(
        _ toast: BLToastMessage?,
        onShown: @escaping @MainActor (_ toast: BLToastMessage) -> Void
    ) -> some View {
        modifier(BLToastModifier(toast: toast, onShown: onShown))
    }
}

// MARK: - Preview

#if DEBUG

#Preview("成功提示") {
    LKColor.bgCanvas
        .blToast(
            BLToastMessage(
                sequence: 1,
                text: "campaigns.reminder.message.added",
                accessibilityIdentifier: BLAccessibilityID.Campaigns.reminderFeedback
            )
        ) { _ in }
}

#endif
