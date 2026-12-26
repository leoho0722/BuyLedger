//
//  UnitTestHostTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing
import UIKit

@testable import BuyLedger

/// 單元測試的 host App 不執行啟動流程的單元測試
struct UnitTestHostTests {

    // spectra-scenario: test-guard-effectiveness / The unit test host shows an empty scene
    /// 驗證 App 進入點沒有交出啟動設定；啟動設定和 Coordinator、共用 Store 在同一段啟動流程建立
    ///
    /// - Throws: 找不到 App 的委派時丟出錯誤
    @Test("單元測試的 host 沒有執行啟動流程")
    @MainActor
    func host_單元測試啟動_沒有交出啟動設定() throws {
        // Given
        let systemDelegate = try #require(UIApplication.shared.delegate)

        // When
        let adaptor = try #require(
            appDelegate(in: systemDelegate),
            "系統的委派沒有持有 AppDelegate"
        )

        // Then
        #expect(adaptor.configureLaunch == nil)
    }

    // spectra-scenario: test-guard-effectiveness / The unit test host shows an empty scene
    /// 驗證啟動設定在單元測試中不呼叫任何服務；未指定的替身被呼叫會讓測試失敗
    @Test("單元測試中的啟動設定不呼叫任何服務")
    func configure_單元測試執行_不呼叫任何服務() {
        // Given
        let status = PersistenceContainer.Status.degraded(reason: "測試用的原因")

        // When
        AppLaunchConfigurator.configure(
            mode: .current,
            firebaseSetupClient: .unset,
            telemetryService: .unset,
            crashDiagnosticsClient: .unset,
            persistenceStatus: status,
            signal: LaunchConfigurationSignal()
        )

        // Then
        // 任何一個服務操作被呼叫時，替身已經讓測試失敗
    }

    /// 驗證略過啟動設定時仍送出訊號，資料遷移不會一直等待；沒有送出時由時間上限判定失敗
    @Test("略過啟動設定時仍放行資料遷移", .timeLimit(.minutes(1)))
    func configure_略過啟動設定_仍送出訊號() async {
        // Given
        let signal = LaunchConfigurationSignal()

        // When
        AppLaunchConfigurator.configure(
            mode: .current,
            firebaseSetupClient: .unset,
            telemetryService: .unset,
            crashDiagnosticsClient: .unset,
            persistenceStatus: .healthy,
            signal: signal
        )

        // Then
        await signal.wait()
    }
}

// MARK: - Private Method

private extension UnitTestHostTests {

    /// 取得 `@UIApplicationDelegateAdaptor` 建立的委派
    ///
    /// - Parameter systemDelegate: UIKit 持有的委派；SwiftUI 以自己的委派包住 App 的委派
    /// - Returns: App 的委派；系統的委派沒有持有時為 `nil`
    @MainActor
    func appDelegate(in systemDelegate: any UIApplicationDelegate) -> AppDelegate? {
        if let appDelegate = systemDelegate as? AppDelegate {
            return appDelegate
        }
        return Mirror(reflecting: systemDelegate).children
            .lazy
            .compactMap { $0.value as? AppDelegate }
            .first
    }
}
