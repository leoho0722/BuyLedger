//
//  BLUITestConfiguration.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/7/24.
//

import Foundation

#if DEBUG

/// UI 測試模式的啟動設定，由 App 的啟動參數解析而來
struct BLUITestConfiguration: Equatable, Sendable {

    // MARK: - Properties

    /// 啟動參數是否帶 `-BLUITest`；為 `false` 時整套 UI 測試掛鉤都不生效
    let isEnabled: Bool

    /// 要注入資料庫的種子情境 (`-BLUITestSeed`)，預設 `.empty`
    let seedProfile: BLUITestSeedProfile

    /// 覆寫「現在」的參考時間 (`-BLUITestNow`)，預設 2026-04-30T00:00:00Z
    let referenceDate: Date

    /// 覆寫 App 內語言 (`-BLUITestLanguage`)；`nil` 代表不覆寫，沿用預設語言
    let language: AppLanguage?

    /// 行事曆權限的模擬結果 (`-BLUITestCalendarAccess`)，預設 `.granted`
    let calendarAccess: CalendarAccessResult

    /// 要模擬的載入失敗情境 (`-BLUITestLoadFailure`)；`nil` 代表不模擬失敗
    let loadFailure: BLUITestLoadFailure?

    /// 讀取失敗前等待的時長 (`-BLUITestReadDelaySeconds`)；`nil` 代表不延遲
    let readDelay: Duration?

    /// 是否讓四種主檔的新增、刪除與改名寫入失敗
    let shouldFailLookupWrites: Bool

    /// 是否依序讓商品類別刪除與新增失敗，供重疊通知的 UI 測試使用
    let shouldStaggerCategoryWriteFailures: Bool

    /// 是否讓開團的儲存與刪除寫入失敗
    let shouldFailCampaignWrites: Bool

    /// 是否讓訂單刪除寫入失敗
    let shouldFailOrderDeletion: Bool

    /// 覆寫預設幣別的三碼代號 (`-BLUITestDefaultCurrency`)；`nil` 代表不覆寫
    let defaultCurrencyCode: String?

    /// 覆寫每月利潤目標 (`-BLUITestMonthlyGoal`，單位 TWD)；`nil` 代表不覆寫
    let monthlyProfitGoalTWD: Int?

    /// 是否使用 AI 商品明細替身
    let shouldUseAISummary: Bool

    /// 啟動時是否已經存過自填的 AI 摘要金鑰 (`-BLUITestOwnAIKey`)
    let hasOwnAIKey: Bool

    /// 是否在啟動時開啟 App 鎖定 (`-BLUITestAppLockEnabled`)
    let isAppLockEnabled: Bool

    /// 還沒選過要不要收集紀錄時是否顯示同意頁 (`-BLUITestOnboarding`)；未帶時記為不同意，直接進入主內容
    let shouldShowTelemetryConsent: Bool

    /// 開啟網頁時是否改成在提示框顯示網址 (`-BLUITestShowOpenedAddress`)；未帶時照常開啟瀏覽器
    let shouldShowOpenedAddress: Bool

    /// UI 測試用的生物辨識情境；預設成功
    let biometricScenario: BLUITestBiometricScenario

    /// UI 測試資料庫的儲存方式；預設每次啟動都重新建立
    let persistenceMode: BLUITestPersistenceMode

    /// 是否清除本機測試資料庫 (`-BLUITestResetPersistentStore`)；僅在 `.persistent` 模式有效
    let shouldResetPersistentStore: Bool

    /// 啟動前是否讓上一次啟動留下的共用資料庫打不開 (`-BLUITestDamageSharedDatabase`)；
    /// 僅在 `.persistent` 模式有效
    let shouldDamageSharedDatabase: Bool

    /// 是否保留 UIView 動畫 (`-BLUITestKeepViewAnimations`)；未帶時 UI 測試模式會關閉動畫
    let shouldKeepViewAnimations: Bool

    // MARK: - Init

    /// 從啟動參數陣列解析設定
    ///
    /// - Parameter arguments: App 啟動參數
    init(arguments: [String]) {
        let parser = BLUITestArgumentParser(arguments: arguments)
        isEnabled = arguments.contains("-BLUITest")
        seedProfile = parser.parseOption(for: "-BLUITestSeed") ?? .empty
        referenceDate = parser.parseReferenceDate()
        language = parser.parseOption(for: "-BLUITestLanguage")
        calendarAccess = parser.parseCalendarAccess()
        loadFailure = parser.parseLoadFailure()
        readDelay = parser.parseReadDelay(for: loadFailure)
        shouldFailLookupWrites = arguments.contains("-BLUITestLookupWriteFailure")
        shouldStaggerCategoryWriteFailures = arguments.contains(
            "-BLUITestStaggerCategoryWriteFailures"
        )
        shouldFailCampaignWrites = arguments.contains("-BLUITestCampaignWriteFailure")
        shouldFailOrderDeletion = arguments.contains("-BLUITestOrderDeleteFailure")
        defaultCurrencyCode = parser.parseCurrencyCode()
        monthlyProfitGoalTWD = parser.parseMonthlyProfitGoal()
        shouldUseAISummary = arguments.contains("-BLUITestAISummary")
        hasOwnAIKey = arguments.contains("-BLUITestOwnAIKey")
        isAppLockEnabled = arguments.contains("-BLUITestAppLockEnabled")
        shouldShowTelemetryConsent = arguments.contains("-BLUITestOnboarding")
        shouldShowOpenedAddress = arguments.contains("-BLUITestShowOpenedAddress")
        biometricScenario = parser.parseBiometricScenario()
        persistenceMode = parser.parseOption(for: "-BLUITestPersistence") ?? .inMemory
        shouldDamageSharedDatabase = parser.shouldDamageSharedDatabase(
            persistenceMode: persistenceMode
        )
        shouldResetPersistentStore = arguments.contains("-BLUITestResetPersistentStore")
        shouldKeepViewAnimations = arguments.contains("-BLUITestKeepViewAnimations")
    }

    /// 從這次啟動的參數解析設定
    init() {
        self.init(arguments: ProcessInfo.processInfo.arguments)
    }
}

// MARK: - Computed Properties

extension BLUITestConfiguration {

    /// 啟動時的使用者設定：從預設值開始，依啟動參數改變語言、預設幣別、月目標、AI 總結、App 鎖定與收集紀錄的選擇
    var initialSettings: SettingsSnapshot {
        var snapshot = SettingsSnapshot()
        snapshot.telemetryConsent = shouldShowTelemetryConsent ? .undecided : .denied

        // `language` 為 `nil` 代表不覆寫，沿用 `SettingsSnapshot` 的預設語言
        if let language {
            snapshot.language = language
        }

        if let defaultCurrencyCode {
            snapshot.defaultCurrency = CurrencyCode(rawValue: defaultCurrencyCode)
        }

        if let monthlyProfitGoalTWD {
            snapshot.monthlyProfitGoalTWD = Decimal(monthlyProfitGoalTWD)
        }

        if shouldUseAISummary {
            snapshot.isAISummaryEnabled = true
        }

        if isAppLockEnabled {
            snapshot.isAppLockEnabled = true
        }
        return snapshot
    }

    /// 帳本、照片與啟動準備的檔案位置，全部在測試自己的目錄；檔案資料庫依種子組合分開
    var launchFileLocations: LaunchFileLocations {
        let rootDirectory: URL = switch persistenceMode {
        case .inMemory:
            .temporaryDirectory.appending(path: "BuyLedgerUITest")

        case .persistent:
            .applicationSupportDirectory.appending(path: "BuyLedgerUITest/\(seedProfile.rawValue)")
        }
        return LaunchFileLocations(rootDirectory: rootDirectory)
    }

    /// 共用資料庫檔案的位置；上一次啟動沒有留下資料庫時沒有這個檔案
    var databaseURL: URL {
        launchFileLocations.databaseDirectory.appending(path: "BuyLedger-shared.db")
    }
}

// MARK: - Internal Method

extension BLUITestConfiguration {

    /// 決定這次啟動要寫入的使用者設定；要顯示同意頁時沿用上一次啟動的選擇，才測得到選擇有保存
    ///
    /// - Parameter previous: 偏好儲存目前的內容，清除過時是預設值
    /// - Returns: 要寫入的使用者設定
    func settings(replacing previous: SettingsSnapshot) -> SettingsSnapshot {
        var snapshot = initialSettings
        if shouldShowTelemetryConsent {
            snapshot.telemetryConsent = previous.telemetryConsent
        }
        return snapshot
    }
}

#endif
