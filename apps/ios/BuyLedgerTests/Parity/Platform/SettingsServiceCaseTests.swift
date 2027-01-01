//
//  SettingsServiceCaseTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// 以現行的 `SettingsService` 比對偏好設定的案例表，共用模組的偏好規則比對同一份檔案
struct SettingsServiceCaseTests {

    // spectra-scenario: app-settings / A fresh install reads the documented monthly goal
    // spectra-scenario: app-settings / A deliberately cleared goal stays cleared
    // spectra-scenario: app-settings / A model equal to the provider default follows the default
    // spectra-scenario: app-settings / A model stored without a provider is not read back
    // spectra-scenario: app-settings / Values written under the existing keys are read after a rename
    // spectra-scenario: app-settings / Values written under the existing keys are read after a rename / the stored keys that stay fixed
    // spectra-scenario: ai-order-summary / A model saved before providers existed is not sent to the new provider
    // spectra-scenario: ai-order-summary / Saving settings writes the provider with the model
    /// 驗證偏好儲存的原始值與設定快照之間的讀寫結果和案例表相同
    @Test("偏好設定的讀寫結果和案例表相同")
    func load_偏好設定案例表_讀寫結果和案例表相同() async {
        // Given
        let subject = PreferencesCasesParity()

        // When
        let mismatch = await ParityFixtureLibrary(sharedDirectory: "platform")
            .mismatch(in: subject)

        // Then
        #expect(mismatch == nil)
    }

    /// 驗證現行服務儲存的月目標讀回來是原本的值
    ///
    /// - Parameter text: 月目標的十進位字串
    /// - Throws: 字串無法讀成十進位數值時由 `#require` 丟出
    @Test("月目標儲存後讀回不變", arguments: ["0", "12345.67", "10000000"])
    func save_月目標_讀回原本的值(_ text: String) throws {
        // Given
        let goal = try #require(Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")))
        var settings = SettingsSnapshot()
        settings.monthlyProfitGoalTWD = goal
        let service = SettingsService(userDefaultsStore: MockUserDefaultsStore())

        // When
        service.save(settings)

        // Then
        #expect(service.load().monthlyProfitGoalTWD == goal)
    }
}
