//
//  SettingsSnapshot.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/31.
//

import Foundation

/// 設定持久化的最小快照，方便一次寫入或讀出全部欄位
struct SettingsSnapshot: Equatable, Sendable {

    // MARK: - Properties

    /// App 介面語言偏好
    var language: AppLanguage

    /// 預設訂單幣別
    var defaultCurrency: CurrencyCode

    /// 每月淨獲利目標 (TWD)
    var monthlyProfitGoalTWD: Decimal

    /// 是否啟用 AI 商品明細總結
    var isAISummaryEnabled: Bool

    /// AI 總結使用的供應商
    var aiSummaryProvider: AISummaryProvider

    /// AI 總結使用的模型名稱，屬於 `aiSummaryProvider`
    var aiSummaryModel: String

    /// 是否啟用 App 鎖定；離開 App 後需驗證解鎖
    var isAppLockEnabled: Bool

    /// 是否同意收集使用情形、當機與執行速度的紀錄
    var telemetryConsent: TelemetryConsent
}

// MARK: - Init

extension SettingsSnapshot {

    /// 建立使用者尚未改過任何設定時套用的值
    init() {
        let provider = AISummaryProvider.anthropic
        self.init(
            language: .traditionalChinese,
            defaultCurrency: .twd,
            monthlyProfitGoalTWD: 80_000,
            isAISummaryEnabled: false,
            aiSummaryProvider: provider,
            aiSummaryModel: provider.defaultModel,
            isAppLockEnabled: false,
            telemetryConsent: .undecided
        )
    }
}
