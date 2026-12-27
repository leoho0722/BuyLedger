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
    /// 驗證一般啟動不改寫使用者設定，也不準備測試的 SwiftData，之後由正式路徑使用磁碟上的檔案
    @Test("一般啟動不改寫設定，也不準備測試的資料庫")
    func prepareLegacyStoreIfNeeded_沒有UI測試參數_由正式路徑準備() {
        // Given
        let settingsService = SettingsService.unset

        // When
        BLUITestHarness.prepareEnvironmentIfNeeded(
            settingsService: settingsService,
            configuration: configuration
        )
        let legacyStore = BLUITestHarness.prepareLegacyStoreIfNeeded(configuration: configuration)

        // Then
        #expect(legacyStore == nil)
    }

    // spectra-scenario: ui-test-launch-harness / Normal launch is unaffected
    /// 驗證一般啟動使用正式的檔案位置與偏好，時間沒有固定，網頁由系統開啟
    @Test("一般啟動使用正式的檔案位置與偏好")
    func init_正式的系統功能_使用正式的位置與來源() {
        // When
        let platform = AppPlatform()

        // Then
        #expect(platform.fixedTime == nil)
        #expect(platform.fixedTimeZone == nil)
        #expect(platform.openWebPage == nil)
        #expect(platform.migrationFileLocations == .production)
        #expect(platform.userDefaultsStore is UserDefaultsStore)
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
