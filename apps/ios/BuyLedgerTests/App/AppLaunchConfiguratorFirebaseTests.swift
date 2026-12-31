//
//  AppLaunchConfiguratorFirebaseTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import Testing

@testable import BuyLedger

/// 啟動時設定 Firebase 與 App Check 的單元測試
@Suite(.timeLimit(.hangLimit))
struct AppLaunchConfiguratorFirebaseTests {

    // spectra-scenario: telemetry-transparency / Telemetry collection follows the stored choice
    // spectra-scenario: telemetry-transparency / Performance instrumentation is configured before initialisation
    /// 驗證保存的選擇在初始化 Firebase 前後都套用，App Check 的提供者也在初始化之前設定
    ///
    /// - Parameters:
    ///   - consent: 保存的選擇
    ///   - isAllowed: 預期是否收集
    @Test(
        "保存的選擇與 App Check 的提供者在初始化 Firebase 之前設定",
        arguments: [
            (.undecided, false), (.granted, true), (.denied, false),
        ] as [(TelemetryConsent, Bool)]
    )
    func configure_一般啟動_初始化之前設定(consent: TelemetryConsent, isAllowed: Bool) {
        // Given
        let log = EventLog()

        var platform = AppPlatform.unset
        platform.firebaseSetupClient = makeSetupClient(log: log)
        platform.telemetryService = makeTelemetryService(log: log)

        // When
        AppLaunchConfigurator(platform: platform, mode: .standard).configure(
            telemetryConsent: consent,
            signal: LaunchConfigurationSignal()
        )

        // Then
        #expect(
            log.events
                == ["初始狀態 \(isAllowed)", "App Check 提供者", "Firebase", "收集 \(isAllowed)"]
        )
    }

    // spectra-scenario: telemetry-transparency / A version that collected before is updated
    /// 驗證只有一般啟動而且沒有同意時，才刪除先前的版本留在裝置上的紀錄
    ///
    /// - Parameters:
    ///   - mode: 這次啟動的執行方式
    ///   - consent: 保存的選擇
    ///   - expected: 預期的操作
    @Test(
        "沒有同意時刪除先前留下的紀錄",
        arguments: [
            (.standard, .undecided, ["刪除先前的紀錄"]),
            (.standard, .denied, ["刪除先前的紀錄"]),
            (.standard, .granted, []),
            (.unitTest, .undecided, []),
            (.uiTest, .undecided, []),
        ] as [(LaunchMode, TelemetryConsent, [String])]
    )
    func discardRecordsWithoutConsent_依選擇與執行方式_決定是否刪除(
        mode: LaunchMode,
        consent: TelemetryConsent,
        expected: [String]
    ) {
        // Given
        let log = EventLog()
        var service = TelemetryService.unset
        service.discardStoredRecords = { log.append("刪除先前的紀錄") }
        var platform = AppPlatform.unset
        platform.telemetryService = service

        // When
        AppLaunchConfigurator(platform: platform, mode: mode)
            .discardRecordsWithoutConsent(telemetryConsent: consent)

        // Then
        #expect(log.events == expected)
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
        AppLaunchConfigurator(platform: .unset, mode: mode).configure(
            telemetryConsent: .granted,
            signal: signal
        )

        // Then
        // 任何一個操作被呼叫時，替身已經讓測試失敗；沒有送出訊號時由時間上限判定失敗
        await signal.wait()
    }

    /// 驗證單元測試的 host 判斷成單元測試，不會走一般啟動
    @Test("單元測試的執行方式判斷正確")
    func init_單元測試執行_判斷成單元測試() {
        #expect(LaunchMode(environment: RuntimeEnvironment()) == .unitTest)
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
        service.prepareCollection = { log.append("初始狀態 \($0)") }
        service.setCollectionAllowed = { log.append("收集 \($0)") }
        return service
    }
}
