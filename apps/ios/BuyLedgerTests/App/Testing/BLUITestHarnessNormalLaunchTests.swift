//
//  BLUITestHarnessNormalLaunchTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import Foundation
import Testing

@testable import BuyLedger

#if DEBUG

/// 沒有帶 UI 測試啟動參數時，`BLUITestHarness` 不改變正式路徑的單元測試
@MainActor
struct BLUITestHarnessNormalLaunchTests {

    // MARK: - Properties

    /// 只有 UI 測試才認得的參數，沒有 `-BLUITest` 時都不生效
    private let configuration = BLUITestConfiguration(
        arguments: ["-BLUITestSeed", "minimalOrders", "-BLUITestMigration", "switched"]
    )

    // spectra-scenario: ui-test-launch-harness / Normal launch is unaffected
    /// 驗證一般啟動不改寫使用者設定，也不建立測試資料庫，之後由正式路徑開啟磁碟上的 SwiftData
    @Test("一般啟動不改寫設定，也不建立測試資料庫")
    func prepareDatabaseIfNeeded_沒有UI測試參數_由正式路徑開啟資料庫() {
        // Given
        let settingsService = SettingsService.unset

        // When
        BLUITestHarness.prepareEnvironmentIfNeeded(
            settingsService: settingsService,
            configuration: configuration
        )
        let persistence = BLUITestHarness.prepareDatabaseIfNeeded(configuration: configuration)

        // Then
        #expect(persistence == nil)
    }

    // spectra-scenario: ui-test-launch-harness / Normal launch is unaffected
    /// 驗證一般啟動使用正式的檔案位置、偏好與設定來源，時間沒有固定
    @Test("一般啟動使用正式的檔案位置與設定來源")
    func init_正式的系統功能_使用正式的位置與來源() {
        // When
        let platform = AppPlatform()

        // Then
        #expect(platform.fixedTime == nil)
        #expect(platform.fixedTimeZone == nil)
        #expect(platform.migrationFileLocations == .production)
        #expect(platform.userDefaultsStore is UserDefaultsStore)
        #expect(platform.appConfigurationStore is AppConfigurationStore)
    }

    // spectra-scenario: ui-test-launch-harness / Normal launch is unaffected
    /// 驗證一般啟動匯入照片時使用正式的照片操作
    ///
    /// - Throws: 建立或關閉共用資料庫失敗時丟出錯誤
    @Test("一般啟動使用正式的照片操作")
    func photoService_沒有UI測試參數_使用正式的操作() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let importResult = PhotoImportResult(photos: [], failedCount: 7)
            let service = PhotoService(
                importPhotos: { _ in importResult },
                discardStagedPhotos: { _ in }
            )

            // When
            let photoService = BLUITestHarness.photoService(
                replacing: service,
                writer: StagedPhotoWriter(environment: environment.object, makeUUID: { UUID() }),
                configuration: configuration
            )

            // Then
            #expect(await photoService.importPhotos([]) == importResult)
        }
    }
}

#endif
