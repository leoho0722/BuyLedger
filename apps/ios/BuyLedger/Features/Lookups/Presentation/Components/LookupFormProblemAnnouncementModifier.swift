//
//  LookupFormProblemAnnouncementModifier.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Accessibility
import Foundation
import SwiftUI

/// 表單出現沒有存成功的原因時，讓 VoiceOver 朗讀說明
private struct LookupFormProblemAnnouncementModifier: ViewModifier {

    // MARK: - Properties

    /// App 語言的 `locale`，用來解析朗讀的文字
    @Environment(\.locale) private var locale

    /// 沒有存成功的原因；沒有時為 `nil`
    let problem: LookupFormProblem?

    /// 寫入失敗時顯示的文字，依表單的種類決定
    let saveFailedMessage: LocalizedStringResource

    // MARK: - Body

    /// 原因出現或改變時朗讀
    ///
    /// 再次送出或載入最新內容時，上一次失敗的原因會先清掉或換回「已在別處修改」，所以再次失敗會再朗讀一次；
    /// 換回時不朗讀，使用者已經知道內容被修改
    ///
    /// - Parameter content: 要套用的表單
    /// - Returns: 會朗讀原因的表單
    func body(content: Content) -> some View {
        content
            .onChange(of: problem) { oldValue, newValue in
                let isReloading = oldValue == .reloadFailed && newValue == .changedElsewhere
                guard let newValue, !isReloading else {
                    return
                }
                announce(newValue)
            }
    }
}

// MARK: - Private Method

private extension LookupFormProblemAnnouncementModifier {

    /// 朗讀原因的說明文字
    ///
    /// - Parameter problem: 沒有存成功的原因
    func announce(_ problem: LookupFormProblem) {
        let message = problem.message(saveFailedMessage: saveFailedMessage)
        var announcement = AttributedString(AppLanguage.resolve(message, locale: locale))
        // 儲存鍵同時恢復可用，預設優先順序的公告可能被它的朗讀打斷
        announcement.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(announcement).post()
    }
}

// MARK: - View Extension

extension View {

    /// 表單出現沒有存成功的原因時，讓 VoiceOver 朗讀說明
    ///
    /// 套用在整個表單，不放在顯示原因的列：表單較長時那一列還在畫面外，不會建立
    ///
    /// - Parameters:
    ///   - problem: 沒有存成功的原因；沒有時為 `nil`
    ///   - saveFailedMessage: 寫入失敗時顯示的文字，依表單的種類決定
    /// - Returns: 會朗讀原因的表單
    func lookupFormProblemAnnouncement(
        for problem: LookupFormProblem?,
        saveFailedMessage: LocalizedStringResource
    ) -> some View {
        modifier(
            LookupFormProblemAnnouncementModifier(
                problem: problem,
                saveFailedMessage: saveFailedMessage
            )
        )
    }
}
