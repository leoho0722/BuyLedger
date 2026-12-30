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

    /// 未指定 `-BLUITestNow` 時的參考時間：2026-04-30T00:00:00Z
    static let defaultReferenceDate = Date(timeIntervalSince1970: 1_777_507_200)

    /// 啟動參數是否帶 `-BLUITest`；為 `false` 時整套 UI 測試掛鉤都不生效
    let isEnabled: Bool

    /// 要注入資料庫的種子情境 (`-BLUITestSeed`)，預設 `.empty`
    let seedProfile: BLUITestSeedProfile

    /// 覆寫「現在」的參考時間 (`-BLUITestNow`)，預設 ``defaultReferenceDate``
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

    /// 啟動時是否已經存過自填的 AI 摘要金鑰 (`-BLUITestOwnAiKey`)
    let hasOwnAIKey: Bool

    /// 是否在啟動時開啟 App 鎖定 (`-BLUITestAppLockEnabled`)
    let isAppLockEnabled: Bool

    /// 還沒選過要不要收集紀錄時是否顯示同意頁 (`-BLUITestOnboarding`)；未帶時記為不同意，直接進入主內容
    let shouldShowTelemetryConsent: Bool

    /// 開啟網頁時是否改成在提示框顯示網址 (`-BLUITestShowOpenedAddress`)；未帶時照常開啟瀏覽器
    let shouldShowOpenedAddress: Bool

    /// UI 測試用的生物辨識情境；預設成功
    let biometricScenario: BLUITestBiometricScenario

    /// UI 測試資料庫的儲存方式；預設為每次啟動重建的記憶體資料庫，切換要中止時一律是檔案
    let persistenceMode: BLUITestPersistenceMode

    /// 是否清除本機測試資料庫 (`-BLUITestResetPersistentStore`)；僅在 `.persistent` 模式有效
    let shouldResetPersistentStore: Bool

    /// 資料遷移從哪一種狀況開始 (`-BLUITestMigration`)；`nil` 代表不經過遷移，種子直接寫進共用資料庫
    let migration: BLUITestMigration?

    /// 啟動前是否讓上一次啟動留下的共用資料庫打不開 (`-BLUITestDamageSharedDatabase`)；
    /// 只在使用檔案資料庫並匯入與切換時有效
    let shouldDamageSharedDatabase: Bool

    /// 是否保留 UIView 動畫 (`-BLUITestKeepViewAnimations`)；未帶時 UI 測試模式會關閉動畫
    let shouldKeepViewAnimations: Bool

    // MARK: - Init

    /// 從啟動參數陣列解析設定
    ///
    /// - Parameter arguments: App 啟動參數
    init(arguments: [String]) {
        isEnabled = arguments.contains("-BLUITest")
        migration = Self.option(for: "-BLUITestMigration", in: arguments)
        seedProfile = Self.seedProfile(for: migration, in: arguments)
        referenceDate = Self.referenceDate(in: arguments)
        language = Self.option(for: "-BLUITestLanguage", in: arguments)
        calendarAccess = Self.calendarAccess(in: arguments)
        loadFailure = Self.loadFailure(in: arguments)
        readDelay = Self.readDelay(for: loadFailure, in: arguments)
        shouldFailLookupWrites = arguments.contains("-BLUITestLookupWriteFailure")
        shouldStaggerCategoryWriteFailures = arguments.contains(
            "-BLUITestStaggerCategoryWriteFailures"
        )
        shouldFailCampaignWrites = arguments.contains("-BLUITestCampaignWriteFailure")
        shouldFailOrderDeletion = arguments.contains("-BLUITestOrderDeleteFailure")
        defaultCurrencyCode = Self.currencyCode(in: arguments)
        monthlyProfitGoalTWD = Self.monthlyProfitGoal(in: arguments)
        shouldUseAISummary = arguments.contains("-BLUITestAiSummary")
        hasOwnAIKey = arguments.contains("-BLUITestOwnAiKey")
        isAppLockEnabled = arguments.contains("-BLUITestAppLockEnabled")
        shouldShowTelemetryConsent = arguments.contains("-BLUITestOnboarding")
        shouldShowOpenedAddress = arguments.contains("-BLUITestShowOpenedAddress")
        biometricScenario = Self.option(for: "-BLUITestBiometricScenario", in: arguments)
            ?? .success
        persistenceMode = Self.persistenceMode(for: migration, in: arguments)
        shouldDamageSharedDatabase = Self.shouldDamageSharedDatabase(
            migration: migration,
            persistenceMode: persistenceMode,
            in: arguments
        )
        shouldResetPersistentStore = arguments.contains("-BLUITestResetPersistentStore")
        shouldKeepViewAnimations = arguments.contains("-BLUITestKeepViewAnimations")
    }
}

// MARK: - Computed Properties

extension BLUITestConfiguration {

    /// 由啟動參數建立的設定
    static var current: Self {
        Self(arguments: ProcessInfo.processInfo.arguments)
    }

    /// 種子是否直接寫進共用資料庫，這時不開啟 SwiftData
    ///
    /// - Note: 要經過匯入與切換時，種子寫進 SwiftData，由正式的流程帶進共用資料庫；第一次安裝沒有種子
    var shouldSeedSharedDatabase: Bool {
        isEnabled && migration == nil
    }

    /// 裝置上是否有放好種子的 SwiftData，等著匯入
    var hasLegacyStore: Bool {
        switch migration {
        case .switched, .notSwitched:
            true

        case .newInstallation, nil:
            false
        }
    }

    /// 啟動前是否清除上一次啟動留下的遷移檔案
    ///
    /// - Note: 留著已經切換的紀錄時不會再切換，也就不會中止，也不是第一次安裝
    var shouldRemoveMigrationFiles: Bool {
        switch persistenceMode {
        case .inMemory:
            true

        case .persistent:
            shouldResetPersistentStore || migration == .notSwitched
                || migration == .newInstallation
        }
    }

    /// 檔案資料庫的位置，依種子 profile 分開；使用記憶體資料庫時沒有這個檔案
    var persistentStoreURL: URL {
        .applicationSupportDirectory
            .appending(path: "BuyLedgerUITest/\(seedProfile.rawValue).store")
    }

    /// 裝置上沒有 SwiftData 時它的位置；放在測試自己的遷移目錄，永遠沒有這個檔案
    var unusedLegacyStoreURL: URL {
        migrationFileLocations.rootDirectory.appending(path: "BuyLedger.store")
    }

    /// 啟動時的使用者設定：從預設值開始，依啟動參數改變語言、預設幣別、月目標、AI 總結、App 鎖定與收集紀錄的選擇
    var initialSettings: SettingsSnapshot {
        var snapshot = SettingsSnapshot.default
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

    /// 資料遷移的檔案位置；記憶體資料庫使用暫存目錄，檔案資料庫放在它的旁邊
    var migrationFileLocations: MigrationFileLocations {
        let rootDirectory: URL
        switch persistenceMode {
        case .inMemory:
            rootDirectory = .temporaryDirectory.appending(path: "BuyLedgerUITestMigration")

        case .persistent:
            rootDirectory = .applicationSupportDirectory
                .appending(path: "BuyLedgerUITest/\(seedProfile.rawValue)-migration")
        }
        return MigrationFileLocations(rootDirectory: rootDirectory)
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

// MARK: - Private Method

private extension BLUITestConfiguration {

    /// 解析以 `String` 為 `rawValue` 的旗標；無效時回傳 `nil`
    ///
    /// - Parameters:
    ///   - flag: 要解析的旗標名 (如 `-BLUITestSeed`)
    ///   - arguments: App 啟動參數
    /// - Returns: 解析出的值；缺值或對不到任何一個值時回 `nil`
    static func option<Option: RawRepresentable>(
        for flag: String,
        in arguments: [String]
    ) -> Option? where Option.RawValue == String {
        guard let raw = value(for: flag, in: arguments) else {
            return nil
        }
        guard let option = Option(rawValue: raw) else {
            warn("\(flag) 的值「\(raw)」無法辨識，改用預設值")
            return nil
        }
        return option
    }

    /// 解析 `-BLUITestCalendarAccess`；只能模擬授權與拒絕
    ///
    /// - Parameter arguments: App 啟動參數
    /// - Returns: 要模擬的行事曆權限；缺值或無法辨識時回 `.granted`
    static func calendarAccess(in arguments: [String]) -> CalendarAccessResult {
        let flag = "-BLUITestCalendarAccess"
        guard let raw = value(for: flag, in: arguments) else {
            return .granted
        }
        let accesses: [String: CalendarAccessResult] = [
            "granted": .granted,
            "denied": .denied,
        ]
        guard let access = accesses[raw] else {
            warn("\(flag) 的值「\(raw)」無法辨識，改用預設值")
            return .granted
        }
        return access
    }

    /// 解析 `-BLUITestLoadFailure`；`none` 代表不模擬失敗
    ///
    /// - Parameter arguments: App 啟動參數
    /// - Returns: 要模擬的載入失敗情境；缺值、`none` 或無法辨識時回 `nil`
    static func loadFailure(in arguments: [String]) -> BLUITestLoadFailure? {
        let flag = "-BLUITestLoadFailure"
        guard let raw = value(for: flag, in: arguments), raw != "none" else {
            return nil
        }
        guard let failure = BLUITestLoadFailure(rawValue: raw) else {
            warn("\(flag) 的值「\(raw)」無法辨識，改用預設值")
            return nil
        }
        return failure
    }

    /// 取得旗標後的值；重複旗標採最後一次
    ///
    /// - Parameters:
    ///   - flag: 要取值的旗標名
    ///   - arguments: App 啟動參數
    /// - Returns: 旗標後面接的值；缺值或後面接的是另一個旗標時回 `nil`
    static func value(for flag: String, in arguments: [String]) -> String? {
        let flagIndices = arguments.indices.filter { arguments[$0] == flag }
        guard let flagIndex = flagIndices.last else {
            return nil
        }
        if flagIndices.count > 1 {
            warn("\(flag) 出現 \(flagIndices.count) 次，採用最後一次的值")
        }
        let valueIndex = arguments.index(after: flagIndex)
        guard valueIndex < arguments.endIndex else {
            warn("\(flag) 後面沒有接值，改用預設值")
            return nil
        }
        let value = arguments[valueIndex]
        guard !isFlagLike(value) else {
            warn("\(flag) 後面接的是另一個旗標「\(value)」，視為缺值、改用預設值")
            return nil
        }
        return value
    }

    /// 印出統一前綴的警告，方便從測試 log 撈出參數問題
    ///
    /// - Parameter message: 警告內容 (不含前綴)
    static func warn(_ message: String) {
        print("[BuyLedger][UITest] \(message)")
    }

    /// 判斷字串是否為旗標：以 `-` 開頭且不是數值 (負數要當成合法的值放行)
    ///
    /// - Parameter value: 待判斷的字串
    /// - Returns: 是旗標回 `true`；負數等可當值的字串回 `false`
    static func isFlagLike(_ value: String) -> Bool {
        guard value.hasPrefix("-") else {
            return false
        }
        return Double(value) == nil
    }

    /// 解析種子資料組合；第一次安裝的裝置上沒有資料，這時忽略種子
    ///
    /// - Parameters:
    ///   - migration: 資料遷移從哪一種狀況開始；不經過遷移時為 `nil`
    ///   - arguments: App 啟動參數
    /// - Returns: 種子資料組合
    static func seedProfile(
        for migration: BLUITestMigration?,
        in arguments: [String]
    ) -> BLUITestSeedProfile {
        let flag = "-BLUITestSeed"
        let profile: BLUITestSeedProfile = option(for: flag, in: arguments) ?? .empty
        guard migration == .newInstallation, profile != .empty else {
            return profile
        }
        warn("\(flag) 的值「\(profile.rawValue)」不能和第一次安裝一起使用，忽略種子")
        return .empty
    }

    /// 解析資料庫的儲存方式；切換靠檔案的空間檢查中止，這時不使用記憶體資料庫
    ///
    /// - Parameters:
    ///   - migration: 資料遷移從哪一種狀況開始；不經過遷移時為 `nil`
    ///   - arguments: App 啟動參數
    /// - Returns: 資料庫的儲存方式
    static func persistenceMode(
        for migration: BLUITestMigration?,
        in arguments: [String]
    ) -> BLUITestPersistenceMode {
        let flag = "-BLUITestPersistence"
        let mode: BLUITestPersistenceMode? = option(for: flag, in: arguments)
        guard migration == .notSwitched else {
            return mode ?? .inMemory
        }
        if mode == .inMemory {
            warn("\(flag) 的值「inMemory」不能讓切換中止，改用檔案資料庫")
        }
        return .persistent
    }

    /// 解析要不要讓共用資料庫打不開；沒有上一次啟動留下的檔案，或種子要直接寫進共用資料庫時不能使用
    ///
    /// - Parameters:
    ///   - migration: 資料遷移從哪一種狀況開始；不經過遷移時為 `nil`
    ///   - persistenceMode: 資料庫的儲存方式
    ///   - arguments: App 啟動參數
    /// - Returns: 要讓共用資料庫打不開時為 `true`
    static func shouldDamageSharedDatabase(
        migration: BLUITestMigration?,
        persistenceMode: BLUITestPersistenceMode,
        in arguments: [String]
    ) -> Bool {
        let flag = "-BLUITestDamageSharedDatabase"
        guard arguments.contains(flag) else {
            return false
        }
        guard migration == .switched, persistenceMode == .persistent else {
            warn("\(flag) 要和檔案資料庫與「-BLUITestMigration switched」一起使用，忽略此旗標")
            return false
        }
        return true
    }

    /// 解析 `-BLUITestNow`，失敗時退回 ``defaultReferenceDate``
    ///
    /// - Parameter arguments: App 啟動參數
    /// - Returns: 解析出的參考時間；缺值或無法解析時回 ``defaultReferenceDate``
    static func referenceDate(in arguments: [String]) -> Date {
        guard let raw = value(for: "-BLUITestNow", in: arguments) else {
            return defaultReferenceDate
        }

        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        if let date = plain.date(from: raw) {
            return date
        }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractional.date(from: raw) {
            return date
        }
        let fullDate = ISO8601DateFormatter()
        fullDate.formatOptions = [.withFullDate]
        fullDate.timeZone = .gmt
        guard let date = fullDate.date(from: raw) else {
            warn("-BLUITestNow 的值「\(raw)」不是可解析的 ISO8601 時間，改用預設參考時間")
            return defaultReferenceDate
        }
        return date
    }

    /// 解析延遲讀取的正整數秒數，無效或沒有延遲情境時印出警告並忽略
    ///
    /// - Parameters:
    ///   - loadFailure: 要模擬的載入失敗情境
    ///   - arguments: App 啟動參數
    /// - Returns: 指定的等待時長；缺值、無效或沒有延遲情境時回 `nil`
    static func readDelay(
        for loadFailure: BLUITestLoadFailure?,
        in arguments: [String]
    ) -> Duration? {
        let flag = "-BLUITestReadDelaySeconds"
        guard loadFailure?.isDelayed == true else {
            if arguments.contains(flag) {
                warn("\(flag) 沒有可套用的延遲情境，忽略此旗標")
            }
            return nil
        }
        if let flagIndex = arguments.lastIndex(of: flag) {
            let valueIndex = arguments.index(after: flagIndex)
            guard valueIndex < arguments.endIndex,
                  !isFlagLike(arguments[valueIndex]) else {
                warn("\(flag) 後面沒有接秒數，不套用讀取延遲")
                return nil
            }
        }
        guard let raw = value(for: flag, in: arguments) else {
            warn("\(flag) 未提供秒數，不套用讀取延遲")
            return nil
        }
        guard let seconds = Int(raw), seconds > 0 else {
            warn("\(flag) 的值「\(raw)」不是正整數秒數，不套用讀取延遲")
            return nil
        }
        return .seconds(seconds)
    }

    /// 解析 `-BLUITestDefaultCurrency`；非三碼英文字母一律視為無效
    ///
    /// - Parameter arguments: App 啟動參數
    /// - Returns: 大寫的三碼幣別代號；缺值或格式不符時回 `nil`
    static func currencyCode(in arguments: [String]) -> String? {
        guard let raw = value(for: "-BLUITestDefaultCurrency", in: arguments) else {
            return nil
        }
        let code = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let isThreeLetters = code.count == 3 && code.allSatisfy { $0.isASCII && $0.isLetter }
        guard isThreeLetters else {
            warn("-BLUITestDefaultCurrency 的值「\(raw)」不是三碼幣別，忽略此旗標")
            return nil
        }
        return code
    }

    /// 解析月獲利目標；無效或負數時回傳 `nil`
    ///
    /// - Parameter arguments: App 啟動參數
    /// - Returns: 每月利潤目標 (TWD)；缺值、非整數或負數時回 `nil`
    static func monthlyProfitGoal(in arguments: [String]) -> Int? {
        guard let raw = value(for: "-BLUITestMonthlyGoal", in: arguments) else {
            return nil
        }
        guard let goal = Int(raw.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            warn("-BLUITestMonthlyGoal 的值「\(raw)」不是整數，忽略此旗標")
            return nil
        }
        guard goal >= 0 else {
            warn("-BLUITestMonthlyGoal 的值「\(raw)」是負數，忽略此旗標")
            return nil
        }
        return goal
    }
}

#endif
