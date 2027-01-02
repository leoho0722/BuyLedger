//
//  BLScreenReaderAnnouncement.swift
//  BuyLedger
//
//  Created by Leo Ho on 2027/1/2.
//

import Accessibility
import Foundation

/// 畫面內容改變時，請 VoiceOver 朗讀的一句話
struct BLScreenReaderAnnouncement: Equatable, Sendable {

    // MARK: - Properties

    /// 朗讀的文字，已依 App 語言解析
    let message: String
}

// MARK: - Internal Method

extension BLScreenReaderAnnouncement {

    /// 讓 VoiceOver 朗讀
    func post() {
        var announcement = AttributedString(message)
        // 焦點或按鈕狀態常在同一刻改變，預設優先順序的公告會被它們的朗讀打斷
        announcement.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(announcement).post()
    }
}
