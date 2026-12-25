//
//  BLFormProblemFeedbackModifier.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Accessibility
import SwiftUI

/// 表單出現新的原因時捲到那一列，並讓 VoiceOver 朗讀說明
private struct BLFormProblemFeedbackModifier: ViewModifier {

    // MARK: - Properties

    /// 使用者是否偏好減少動態效果
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 表單正在說明的原因；沒有時為 `nil`
    let notice: BLFormProblemNotice?

    // MARK: - Body

    /// 原因出現或改變時捲動並朗讀，消失時不動作
    ///
    /// - Parameter content: 要套用的表單
    /// - Returns: 會捲到原因並朗讀的表單
    func body(content: Content) -> some View {
        ScrollViewReader { proxy in
            content
                .onChange(of: notice) { previous, current in
                    guard let current else {
                        return
                    }
                    withAnimation(reduceMotion ? nil : .default) {
                        proxy.scrollTo(current.row, anchor: .center)
                    }
                    if current.needsAnnouncement(replacing: previous) {
                        announce(current.message)
                    }
                }
        }
    }
}

// MARK: - Private Method

private extension BLFormProblemFeedbackModifier {

    /// 讓 VoiceOver 朗讀說明
    ///
    /// - Parameter message: 說明文字
    func announce(_ message: String) {
        var announcement = AttributedString(message)
        // 儲存鍵同時恢復可用，預設優先順序的公告可能被它的朗讀打斷
        announcement.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(announcement).post()
    }
}

// MARK: - View Extension

extension View {

    /// 表單出現新的原因時捲到那一列，並讓 VoiceOver 朗讀說明
    ///
    /// 套用在整個表單，不放在顯示原因的列：放大字級時那一列還在畫面外，不會建立。表單會整個換掉時套用在外層，
    /// 換掉的期間給 `nil`；要在同一個 `NavigationStack` 之內，否則捲不到
    ///
    /// - Parameter notice: 表單正在說明的原因；同一次更新內清除又換回同一個原因時視為沒有改變，不再捲動與朗讀
    /// - Returns: 會捲到原因並朗讀的表單
    func blFormProblemFeedback(_ notice: BLFormProblemNotice?) -> some View {
        modifier(BLFormProblemFeedbackModifier(notice: notice))
    }
}
