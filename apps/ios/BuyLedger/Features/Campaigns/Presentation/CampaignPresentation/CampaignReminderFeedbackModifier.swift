//
//  CampaignReminderFeedbackModifier.swift
//  BuyLedger
//
//  Created by Leo Ho on 2027/1/2.
//

import Accessibility
import LeoKit
import SwiftUI

/// 在畫面底部短暫顯示提醒的成功提示，並讓 VoiceOver 朗讀
private struct CampaignReminderFeedbackModifier: ViewModifier {

    // MARK: - Properties

    /// 使用者是否偏好減少動態效果
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 這一刻要顯示的提示；沒有時為 `nil`
    let feedback: CampaignReminderFeedback?

    /// 提示的顯示時間
    let duration: Duration

    /// 提示顯示完時執行的動作
    let onShown: @MainActor (_ feedback: CampaignReminderFeedback) -> Void

    // MARK: - Body

    /// 提示疊在底部，不擋住底下的操作
    ///
    /// - Parameter content: 要顯示提示的畫面
    /// - Returns: 會顯示提示的畫面
    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                toast
                    .animation(reduceMotion ? nil : .default, value: feedback)
            }
            .task(id: feedback) {
                await present()
            }
    }
}

// MARK: - Private Views

private extension CampaignReminderFeedbackModifier {

    /// 提示的內容，沒有時不佔位置
    @ViewBuilder
    var toast: some View {
        if let feedback {
            LKToast(
                AppLanguage(locale: locale).resolve(feedback.message),
                systemImage: "checkmark.circle"
            )
            .accessibilityIdentifier(BLAccessibilityID.Campaigns.reminderFeedback)
            .padding(LKSpacing.spacing16)
            .allowsHitTesting(false)
            .transition(.opacity)
        }
    }
}

// MARK: - Private Method

private extension CampaignReminderFeedbackModifier {

    /// 朗讀目前的提示，時間到後告知已經顯示完；中途離開畫面或被確認框蓋住時不告知，之後再顯示一次
    func present() async {
        guard let feedback else {
            return
        }
        announce(AppLanguage(locale: locale).resolve(feedback.message))
        do {
            try await Task.sleep(for: duration)
        } catch {
            return
        }
        onShown(feedback)
    }

    /// 讓 VoiceOver 朗讀提示
    ///
    /// - Parameter message: 提示的文字
    func announce(_ message: String) {
        var announcement = AttributedString(message)
        // 表單剛關閉，預設優先順序的公告會被清單取得焦點時的朗讀打斷
        announcement.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(announcement).post()
    }
}

// MARK: - View Extension

extension View {

    /// 在畫面底部短暫顯示提醒的成功提示，並讓 VoiceOver 朗讀
    ///
    /// - Parameters:
    ///   - feedback: 這一刻要顯示的提示；還不能顯示或沒有時為 `nil`
    ///   - duration: 提示的顯示時間
    ///   - onShown: 提示顯示完時執行的動作
    /// - Returns: 會顯示提示的畫面
    func campaignReminderFeedback(
        _ feedback: CampaignReminderFeedback?,
        duration: Duration = .seconds(4),
        onShown: @escaping @MainActor (_ feedback: CampaignReminderFeedback) -> Void
    ) -> some View {
        modifier(
            CampaignReminderFeedbackModifier(
                feedback: feedback,
                duration: duration,
                onShown: onShown
            )
        )
    }
}

// MARK: - Preview

#if DEBUG

#Preview("提醒已加入行事曆") {
    LKColor.bgCanvas
        .campaignReminderFeedback(CampaignReminderFeedback(sequence: 1, change: .added)) { _ in }
}

#endif
