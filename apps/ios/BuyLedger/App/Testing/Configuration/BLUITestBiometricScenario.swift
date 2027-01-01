//
//  BLUITestBiometricScenario.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/3.
//

#if DEBUG

/// UI 測試要模擬的本機驗證情境
struct BLUITestBiometricScenario: Equatable, Sendable {

    // MARK: - Properties

    /// 驗證回傳的結果
    let result: BiometricAuthService.AuthenticationResult

    /// 回傳結果之前等待的時長；`nil` 代表不等待
    var delay: Duration?
}

// MARK: - Init

extension BLUITestBiometricScenario {

    /// 依啟動參數的值建立情境，無法辨識時為 `nil`
    ///
    /// - Parameter argument: `-BLUITestBiometricScenario` 的值
    init?(argument: String) {
        switch argument {
        case "success":
            self.init(result: .success)

        case "successDelayed":
            // 讓 UI 測試先看到鎖定畫面，並在預設 8 秒的讀取延遲結束前解鎖
            self.init(result: .success, delay: .seconds(4))

        case "failure":
            // 讓 UI 測試觀察到重試的中間狀態
            self.init(result: .failure, delay: .seconds(3))

        default:
            return nil
        }
    }
}

#endif
