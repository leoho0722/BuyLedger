//
//  AppLaunchConfiguratorFirebaseTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import Testing

@testable import BuyLedger

/// 啟動時設定 Firebase 與 App Check 的單元測試
@Suite(.timeLimit(.minutes(1)))
struct AppLaunchConfiguratorFirebaseTests {

    /// 驗證 App Check 的提供者與 Performance 的初始狀態都在初始化 Firebase 之前設定，之後設定不會生效
    @Test("App Check 的提供者在初始化 Firebase 之前設定")
    func configure_一般啟動_提供者早於初始化() {
        // Given
        let log = EventLog()

        // When
        AppLaunchConfigurator.configure(
            mode: .standard,
            firebaseSetupClient: makeSetupClient(log: log),
            telemetryService: makeTelemetryService(log: log),
            crashDiagnosticsClient: .unset,
            persistenceStatus: .healthy,
            signal: LaunchConfigurationSignal()
        )

        // Then
        #expect(log.events == ["Performance 初始狀態", "App Check 提供者", "Firebase", "遙測"])
    }

    // spectra-scenario: backend-client-access / A UI test launch
    /// 驗證單元測試與 UI 測試的啟動都不碰 Firebase 與 App Check，仍送出訊號
    ///
    /// - Parameter mode: 測試的執行方式
    @Test("測試的啟動不初始化 Firebase 與 App Check", arguments: [LaunchMode.unitTest, .uiTest])
    func configure_測試的啟動_不碰Firebase(mode: LaunchMode) async {
        // Given
        let signal = LaunchConfigurationSignal()

        // When
        AppLaunchConfigurator.configure(
            mode: mode,
            firebaseSetupClient: .unset,
            telemetryService: .unset,
            crashDiagnosticsClient: .unset,
            persistenceStatus: .degraded(reason: "測試用的原因"),
            signal: signal
        )

        // Then
        // 任何一個操作被呼叫時，替身已經讓測試失敗；沒有送出訊號時由時間上限判定失敗
        await signal.wait()
    }

    /// 驗證單元測試的 host 判斷成單元測試，不會走一般啟動
    @Test("單元測試的執行方式判斷正確")
    func current_單元測試執行_判斷成單元測試() {
        #expect(LaunchMode.current == .unitTest)
    }
}

// MARK: - Private Method

private extension AppLaunchConfiguratorFirebaseTests {

    /// 建立只記錄呼叫順序的 Firebase 設定
    ///
    /// - Parameter log: 記錄呼叫順序的位置
    /// - Returns: 不初始化 Firebase 的替身
    func makeSetupClient(log: EventLog) -> FirebaseSetupClient {
        FirebaseSetupClient(
            installAppCheckProvider: { log.append("App Check 提供者") },
            configureApp: { log.append("Firebase") }
        )
    }

    /// 建立只記錄呼叫順序的遙測
    ///
    /// - Parameter log: 記錄呼叫順序的位置
    /// - Returns: 不送出資料的替身
    func makeTelemetryService(log: EventLog) -> TelemetryService {
        var service = TelemetryService.unset
        service.enablePreInitializationCollection = { log.append("Performance 初始狀態") }
        service.enableCollection = { log.append("遙測") }
        return service
    }
}
