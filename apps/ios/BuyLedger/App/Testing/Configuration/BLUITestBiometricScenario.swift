//
//  BLUITestBiometricScenario.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/3.
//

#if DEBUG

/// UI 測試要模擬的本機驗證情境
struct BLUITestBiometricScenario: RawRepresentable, Equatable, Sendable {

    // MARK: - Properties

    /// 驗證一律成功
    static let success = BLUITestBiometricScenario(
        rawValue: "success",
        result: .success,
        delay: nil
    )

    /// 驗證延遲後成功，讓解鎖發生在啟動的資料讀取進行中
    ///
    /// - Note: 延遲讓 UI 測試先看到鎖定畫面，並在預設 8 秒的讀取延遲結束前解鎖
    static let successDelayed = BLUITestBiometricScenario(
        rawValue: "successDelayed",
        result: .success,
        delay: .seconds(4)
    )

    /// 驗證一律失敗
    ///
    /// - Note: 失敗前的延遲讓 UI 測試觀察到重試的中間狀態
    static let failure = BLUITestBiometricScenario(
        rawValue: "failure",
        result: .failure,
        delay: .seconds(3)
    )

    /// 每一種情境，解析啟動參數時從這裡找出相同字串的一組
    static let all = [success, successDelayed, failure]

    /// 傳給 `-BLUITestBiometricScenario` 的值
    let rawValue: String

    /// 驗證回傳的結果
    let result: BiometricAuthService.AuthenticationResult

    /// 回傳結果之前等待的時長；`nil` 代表不等待
    let delay: Duration?
}

// MARK: - Init

extension BLUITestBiometricScenario {

    /// 依啟動參數的值找出情境
    ///
    /// - Parameter rawValue: `-BLUITestBiometricScenario` 的值
    init?(rawValue: String) {
        guard let scenario = Self.all.first(where: { $0.rawValue == rawValue }) else {
            return nil
        }
        self = scenario
    }
}

#endif
