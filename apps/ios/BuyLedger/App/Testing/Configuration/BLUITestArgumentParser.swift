//
//  BLUITestArgumentParser.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/31.
//

import Foundation

#if DEBUG

/// 解析 UI 測試的啟動參數；值無效時印出警告並改用預設值
struct BLUITestArgumentParser {

    // MARK: - Properties

    /// App 啟動參數
    let arguments: [String]

    /// 未指定 `-BLUITestNow` 時的參考時間：2026-04-30T00:00:00Z
    private let defaultReferenceDate = Date(timeIntervalSince1970: 1_777_507_200)

    // MARK: - Init

    /// 建立解析指定啟動參數的解析器
    ///
    /// - Parameter arguments: App 啟動參數
    init(arguments: [String]) {
        self.arguments = arguments
    }
}

// MARK: - Internal Method

extension BLUITestArgumentParser {

    /// 解析以 `String` 為 `rawValue` 的旗標；無效時回傳 `nil`
    ///
    /// - Parameter flag: 要解析的旗標名 (如 `-BLUITestSeed`)
    /// - Returns: 解析出的值；缺值或對不到任何一個值時回 `nil`
    func parseOption<Option: RawRepresentable>(
        for flag: String
    ) -> Option? where Option.RawValue == String {
        guard let raw = value(for: flag) else {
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
    /// - Returns: 要模擬的行事曆權限；缺值或無法辨識時回 `.granted`
    func parseCalendarAccess() -> CalendarAccessResult {
        let flag = "-BLUITestCalendarAccess"
        guard let raw = value(for: flag) else {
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
    /// - Returns: 要模擬的載入失敗情境；缺值、`none` 或無法辨識時回 `nil`
    func parseLoadFailure() -> BLUITestLoadFailure? {
        let flag = "-BLUITestLoadFailure"
        guard let raw = value(for: flag), raw != "none" else {
            return nil
        }
        guard let failure = BLUITestLoadFailure(argument: raw) else {
            warn("\(flag) 的值「\(raw)」無法辨識，改用預設值")
            return nil
        }
        return failure
    }

    /// 解析 `-BLUITestBiometricScenario`
    ///
    /// - Returns: 要模擬的本機驗證情境；缺值或無法辨識時為驗證一律成功
    func parseBiometricScenario() -> BLUITestBiometricScenario {
        let flag = "-BLUITestBiometricScenario"
        guard let raw = value(for: flag) else {
            return BLUITestBiometricScenario(result: .success)
        }
        guard let scenario = BLUITestBiometricScenario(argument: raw) else {
            warn("\(flag) 的值「\(raw)」無法辨識，改用預設值")
            return BLUITestBiometricScenario(result: .success)
        }
        return scenario
    }

    /// 解析種子資料組合；第一次安裝的裝置上沒有資料，這時忽略種子
    ///
    /// - Parameter migration: 資料遷移從哪一種狀況開始；不經過遷移時為 `nil`
    /// - Returns: 種子資料組合
    func parseSeedProfile(for migration: BLUITestMigration?) -> BLUITestSeedProfile {
        let flag = "-BLUITestSeed"
        let profile: BLUITestSeedProfile = parseOption(for: flag) ?? .empty
        guard migration == .newInstallation, profile != .empty else {
            return profile
        }
        warn("\(flag) 的值「\(profile.rawValue)」不能和第一次安裝一起使用，忽略種子")
        return .empty
    }

    /// 解析資料庫的儲存方式；切換靠檔案的空間檢查中止，這時不使用記憶體資料庫
    ///
    /// - Parameter migration: 資料遷移從哪一種狀況開始；不經過遷移時為 `nil`
    /// - Returns: 資料庫的儲存方式
    func parsePersistenceMode(for migration: BLUITestMigration?) -> BLUITestPersistenceMode {
        let flag = "-BLUITestPersistence"
        let mode: BLUITestPersistenceMode? = parseOption(for: flag)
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
    /// - Returns: 要讓共用資料庫打不開時為 `true`
    func shouldDamageSharedDatabase(
        migration: BLUITestMigration?,
        persistenceMode: BLUITestPersistenceMode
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
    /// - Returns: 解析出的參考時間；缺值或無法解析時回 ``defaultReferenceDate``
    func parseReferenceDate() -> Date {
        guard let raw = value(for: "-BLUITestNow") else {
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
    /// - Parameter loadFailure: 要模擬的載入失敗情境
    /// - Returns: 指定的等待時長；缺值、無效或沒有延遲情境時回 `nil`
    func parseReadDelay(for loadFailure: BLUITestLoadFailure?) -> Duration? {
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
        guard let raw = value(for: flag) else {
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
    /// - Returns: 大寫的三碼幣別代號；缺值或格式不符時回 `nil`
    func parseCurrencyCode() -> String? {
        guard let raw = value(for: "-BLUITestDefaultCurrency") else {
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
    /// - Returns: 每月利潤目標 (TWD)；缺值、非整數或負數時回 `nil`
    func parseMonthlyProfitGoal() -> Int? {
        guard let raw = value(for: "-BLUITestMonthlyGoal") else {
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

// MARK: - Private Method

private extension BLUITestArgumentParser {

    /// 取得旗標後的值；重複旗標採最後一次
    ///
    /// - Parameter flag: 要取值的旗標名
    /// - Returns: 旗標後面接的值；缺值或後面接的是另一個旗標時回 `nil`
    func value(for flag: String) -> String? {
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
    func warn(_ message: String) {
        print("[BuyLedger][UITest] \(message)")
    }

    /// 判斷字串是否為旗標：以 `-` 開頭且不是數值 (負數要當成合法的值放行)
    ///
    /// - Parameter value: 待判斷的字串
    /// - Returns: 是旗標回 `true`；負數等可當值的字串回 `false`
    func isFlagLike(_ value: String) -> Bool {
        guard value.hasPrefix("-") else {
            return false
        }
        return Double(value) == nil
    }
}

#endif
