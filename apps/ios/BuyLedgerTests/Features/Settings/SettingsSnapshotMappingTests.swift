//
//  SettingsSnapshotMappingTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import Foundation
import Testing

@testable import BuyLedger

/// 共用模組的偏好對映成 `SettingsSnapshot` 與 `AppLanguage` 的單元測試
@MainActor
struct SettingsSnapshotMappingTests {

    // MARK: - Properties

    /// 收下讀不懂的欄位紀錄
    private let faults = EventLog()

    /// 測試使用的讀取器，紀錄寫進 `faults`
    private let reader: SharedFieldReader

    // MARK: - Init

    /// 建立把紀錄寫進 `faults` 的讀取器
    init() {
        let faults = faults
        reader = SharedFieldReader(screenName: "設定頁", record: { faults.append($0) })
    }

    /// 驗證共用模組偏好的每個欄位都對映到設定快照
    @Test("共用模組的偏好逐欄對映成設定快照")
    func init_共用模組的偏好_欄位逐一對映() {
        // Given
        let preferences = makePreferences()

        // When
        let snapshot = SettingsSnapshot(preferences, reader: .failingOnUnreadable)

        // Then
        #expect(
            snapshot == SettingsSnapshot(
                language: .english,
                defaultCurrency: .usd,
                monthlyProfitGoalTWD: .literal("12345.67"),
                isAISummaryEnabled: true,
                aiSummaryProvider: .anthropic,
                aiSummaryModel: "claude-haiku-5-5",
                isBiometricUnlockEnabled: true
            )
        )
    }

    /// 驗證跟隨預設時，設定快照的模型是內建的預設模型
    @Test("沒有選過模型時使用內建的預設模型")
    func init_沒有選過模型_使用內建的預設模型() {
        // Given
        let preferences = makePreferences(aiSummaryModel: nil)

        // When
        let snapshot = SettingsSnapshot(preferences, reader: .failingOnUnreadable)

        // Then
        #expect(snapshot.aiSummaryModel == "claude-sonnet-5-6")
    }

    /// 驗證共用模組的預設偏好和 App 的預設快照相同，兩邊不會各有一套預設值
    @Test("共用模組的預設偏好和 App 的預設快照相同")
    func init_共用模組的預設偏好_和預設快照相同() {
        // Given
        let preferences = SharedCapabilities.Preferences.Companion.shared.defaults

        // When
        let snapshot = SettingsSnapshot(preferences, reader: .failingOnUnreadable)

        // Then
        #expect(snapshot == .default)
    }

    /// 驗證月度目標格式錯誤時使用預設目標而不是 0，並記一筆只有欄位名稱的紀錄
    @Test("月度目標格式錯誤時使用預設目標，紀錄只寫欄位名稱")
    func init_月度目標格式錯誤_使用預設目標並只記欄位名稱() {
        // Given
        let preferences = makePreferences(monthlyProfitGoalTwd: "1,5")

        // When
        let snapshot = SettingsSnapshot(preferences, reader: reader)

        // Then
        #expect(snapshot.monthlyProfitGoalTWD == 80_000)
        #expect(faults.events == ["設定頁的欄位讀不懂：monthlyProfitGoalTwd"])
    }

    /// 驗證供應商讀不懂時，供應商與模型一起使用預設值，不把別家的模型配給預設供應商
    @Test("供應商讀不懂時供應商與模型一起使用預設值")
    func init_供應商讀不懂_供應商與模型都使用預設值() {
        // Given
        let preferences = makePreferences(aiSummaryProviderId: "unknown", aiSummaryModel: "other")

        // When
        let snapshot = SettingsSnapshot(preferences, reader: reader)

        // Then
        #expect(snapshot.aiSummaryProvider == .anthropic)
        #expect(snapshot.aiSummaryModel == "claude-sonnet-5-6")
        #expect(faults.events == ["設定頁的欄位讀不懂：aiSummaryProviderId"])
    }

    /// 驗證 App 的兩種語言各對映成共用模組的語言，再對映回來不變
    @Test("App 的語言和共用模組的語言互相對映")
    func sharedLanguage_兩種語言_互相對映() {
        // Given
        let languages: [AppLanguage] = [.traditionalChinese, .english]

        // When
        let sharedLanguages = languages.map(\.sharedLanguage)

        // Then
        #expect(sharedLanguages == [.TRADITIONAL_CHINESE, .ENGLISH])
        #expect(sharedLanguages.map { AppLanguage($0) } == languages)
        #expect(sharedLanguages.map(\.storedValue) == languages.map(\.rawValue))
    }
}

// MARK: - Private Method

private extension SettingsSnapshotMappingTests {

    /// 建立每個欄位都不是預設值的共用模組偏好
    ///
    /// - Parameters:
    ///   - monthlyProfitGoalTwd: 月度目標的字串
    ///   - aiSummaryProviderId: 供應商的識別值
    ///   - aiSummaryModel: 使用者選擇的模型；`nil` 代表跟隨預設
    /// - Returns: 共用模組的偏好
    func makePreferences(
        monthlyProfitGoalTwd: String = "12345.67",
        aiSummaryProviderId: String = "anthropic",
        aiSummaryModel: String? = "claude-haiku-5-5"
    ) -> SharedCapabilities.Preferences {
        SharedCapabilities.Preferences(
            language: .ENGLISH,
            defaultCurrencyCode: "USD",
            monthlyProfitGoalTwd: monthlyProfitGoalTwd,
            isAiSummaryEnabled: true,
            aiSummaryProviderId: aiSummaryProviderId,
            aiSummaryModel: aiSummaryModel,
            isBiometricUnlockEnabled: true
        )
    }
}
