//
//  AppPlatformBLUITestTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedCapabilities
import Foundation
import SwiftData
import Testing

@testable import BuyLedger

#if DEBUG

/// UI 測試使用的 `AppPlatform` 依啟動參數替換系統功能的單元測試
@Suite(.timeLimit(.hangLimit))
struct AppPlatformBLUITestTests {

    // MARK: - Properties

    /// 啟動參數指定的現在 (2026-07-18 03:00:00 UTC)，和沒有指定時的預設時間不同
    private let referenceTime = Date(timeIntervalSince1970: 1_784_343_600)

    // spectra-scenario: app-layer-boundaries / A UI test launches with a fixed time
    // spectra-scenario: ui-test-launch-harness / Date-dependent grouping is stable
    /// 驗證啟動參數指定的時間同時交給目前時間、共用模組的時鐘、匯率日期與幣別清單的更新時間
    ///
    /// - Throws: 讀取匯率或刷新幣別清單失敗時丟出錯誤
    @Test("指定的時間交給每一個使用時間的物件")
    func init_指定參考時間_每個物件收到同一個時間() async throws {
        // Given
        let platform = AppPlatform(
            configuration: BLUITestConfiguration(
                arguments: ["-BLUITest", "-BLUITestNow", "2026-07-18T03:00:00Z"]
            )
        )
        let cache = RecordingCurrencyCache()

        // When
        let sharedConfiguration = AppLaunchConfigurator(platform: platform, mode: .uiTest)
            .makeSharedConfiguration()
        let rates = try await platform.exchangeRateService.fetchLatest(.twd)
        let isRefreshed = try await platform.makeCurrencyMetadataService(cache).refreshIfStale(0)

        // Then
        #expect(platform.now() == referenceTime)
        #expect(platform.fixedTime == referenceTime)
        #expect(platform.fixedTimeZone == .gmt)
        #expect(sharedConfiguration.clockEpochMillis == 1_784_343_600_000)
        #expect(rates.date == referenceTime)
        #expect(rates.source == "Example Rates")
        #expect(isRefreshed)
        #expect(cache.content.updatedAt == referenceTime)
    }

    /// 驗證只有帶參數時才改成顯示網址，沒有帶時不取代系統的方式
    @Test("帶參數才改成顯示要開啟的網址")
    func openWebPage_依啟動參數_決定是否取代系統的方式() {
        // Given
        let argument = "-BLUITestShowOpenedAddress"

        // When
        let defaultPlatform = AppPlatform(
            configuration: BLUITestConfiguration(arguments: ["-BLUITest"])
        )
        let recordingPlatform = AppPlatform(
            configuration: BLUITestConfiguration(arguments: ["-BLUITest", argument])
        )

        // Then
        #expect(defaultPlatform.openWebPage == nil)
        #expect(recordingPlatform.openWebPage != nil)
    }

    // spectra-scenario: ai-order-summary / A custom model is available only in Debug
    /// 驗證 Debug 建置告訴共用模組可以自行輸入選單以外的 AI 摘要模型
    @Test("Debug 建置可以自行輸入 AI 摘要的模型")
    func makeSharedConfiguration_Debug建置_可以自行輸入模型() {
        // Given
        let platform = AppPlatform(configuration: BLUITestConfiguration(arguments: ["-BLUITest"]))

        // When
        let sharedConfiguration = AppLaunchConfigurator(platform: platform, mode: .uiTest)
            .makeSharedConfiguration()

        // Then
        #expect(sharedConfiguration.allowsCustomAIModels)
    }

    // spectra-scenario: app-layer-boundaries / A UI test launches with a fixed time
    /// 驗證經資料遷移的測試資料日期由指定的時間推算，匯入時讀到放好的測試資料
    ///
    /// - Throws: 讀取資料庫失敗或沒有準備測試資料庫時丟出錯誤
    /// - Note: 整個啟動只建立一個容器由 `MigrationOwnershipScanTests` 檢查
    @Test("測試資料的日期由指定的時間推算")
    @MainActor
    func prepareLegacyStoreIfNeeded_指定參考時間_讀到由它推算的測試資料() async throws {
        // Given
        let configuration = BLUITestConfiguration(
            arguments: [
                "-BLUITest",
                "-BLUITestNow", "2026-07-18T03:00:00Z",
                "-BLUITestSeed", "minimalOrders",
                "-BLUITestMigration", "switched",
            ]
        )

        // When
        let prepared = TestContainerCreationLock().withLock {
            BLUITestHarness(configuration: configuration).prepareLegacyStoreIfNeeded()
        }
        let legacyStore = try #require(prepared)
        let access = legacyStore.open()
        let dates = try await legacyStore.read { context throws(PersistenceError) in
            try context.mapFetch {
                try $0.fetch(FetchDescriptor<OrderRecord>()).map(\.date).sorted(by: >)
            }
        }

        // Then
        #expect(legacyStore.fileURL == nil)
        #expect(access == .opened)
        #expect(
            dates == [
                Date(timeIntervalSince1970: 1_784_332_800),
                Date(timeIntervalSince1970: 1_784_246_400),
                Date(timeIntervalSince1970: 1_783_728_000),
            ]
        )
    }

    // spectra-scenario: persistence-failure-recovery / A UI test launch does not open the production store
    // spectra-scenario: ui-test-launch-harness / A default UI test launch
    /// 驗證沒有指定遷移時裝置上沒有 SwiftData，也不使用正式的檔案；種子由共用資料庫直接寫入
    ///
    /// - Throws: 沒有準備測試資料庫時丟出錯誤
    @Test("沒有指定遷移時裝置上沒有 SwiftData")
    @MainActor
    func prepareLegacyStoreIfNeeded_沒有指定遷移_裝置上沒有SwiftData() throws {
        // Given
        let configuration = BLUITestConfiguration(
            arguments: ["-BLUITest", "-BLUITestSeed", "minimalOrders"]
        )

        // When
        let legacyStore = try #require(
            BLUITestHarness(configuration: configuration).prepareLegacyStoreIfNeeded()
        )

        // Then
        #expect(legacyStore.access == .missing)
        #expect(legacyStore.fileURL == configuration.unusedLegacyStoreURL)
        #expect(
            legacyStore.fileURL
                != URL.applicationSupportDirectory.appending(path: "BuyLedger.store")
        )
    }

    /// 驗證識別碼每次啟動都從零開始依序加一
    @Test("識別碼從零開始依序加一")
    func makeUUID_連續產生_從零開始依序加一() {
        // Given
        let platform = AppPlatform(configuration: BLUITestConfiguration(arguments: ["-BLUITest"]))

        // When
        let identifiers = (0..<3).map { _ in platform.makeUUID().uuidString }

        // Then
        #expect(
            identifiers == [
                "00000000-0000-0000-0000-000000000000",
                "00000000-0000-0000-0000-000000000001",
                "00000000-0000-0000-0000-000000000002",
            ]
        )
    }

    // spectra-scenario: ui-test-launch-harness / Starting with a saved key
    /// 驗證自填金鑰存在記憶體的替身，帶參數時一開始就存過，沒有帶時是空的
    ///
    /// - Throws: 讀取金鑰丟出錯誤
    @Test("自填金鑰存在記憶體，依啟動參數決定一開始有沒有")
    func credentialStore_依啟動參數_決定一開始有沒有金鑰() async throws {
        // Given
        let empty = AppPlatform(configuration: BLUITestConfiguration(arguments: ["-BLUITest"]))
        let saved = AppPlatform(
            configuration: BLUITestConfiguration(arguments: ["-BLUITest", "-BLUITestOwnAIKey"])
        )

        // When
        let emptyKey = try await empty.credentialStore.credential(for: "anthropic")
        let savedKey = try await saved.credentialStore.credential(for: "anthropic")

        // Then
        #expect(empty.credentialStore is BLUITestCredentialStore)
        #expect(emptyKey == nil)
        #expect(savedKey == "ui-test-own-key")
    }

    // spectra-scenario: ui-test-launch-harness / UI test launch activates the harness
    /// 驗證行事曆權限依啟動參數模擬，不詢問系統
    ///
    /// - Parameters:
    ///   - value: `-BLUITestCalendarAccess` 的值
    ///   - expected: 預期的權限
    @Test(
        "行事曆權限依啟動參數模擬",
        arguments: [("granted", .granted), ("denied", .denied)] as [(String, CalendarAccessResult)]
    )
    func calendarReminderService_指定權限_回報指定的權限(
        value: String,
        expected: CalendarAccessResult
    ) async {
        // Given
        let service = AppPlatform(
            configuration: BLUITestConfiguration(
                arguments: ["-BLUITest", "-BLUITestCalendarAccess", value]
            )
        ).calendarReminderService

        // When
        let requestedAccess = await service.requestAccess()

        // Then
        #expect(service.currentAccess() == expected)
        #expect(requestedAccess == expected)
    }

    /// 驗證要求主檔讀取失敗時，幣別清單的讀取與刷新都失敗，也沒有寫入快取
    @Test("主檔讀取失敗時幣別清單一起失敗")
    func makeCurrencyMetadataService_要求主檔讀取失敗_讀取與刷新都失敗() async {
        // Given
        let platform = AppPlatform(
            configuration: BLUITestConfiguration(
                arguments: ["-BLUITest", "-BLUITestLoadFailure", "lookups"]
            )
        )
        let cache = RecordingCurrencyCache()

        // When
        let service = platform.makeCurrencyMetadataService(cache)

        // Then
        await #expect(throws: CurrencyMetadataServiceError.self) {
            _ = try await service.fetchCodes()
        }
        await #expect(throws: CurrencyMetadataServiceError.self) {
            _ = try await service.refreshIfStale(0)
        }
        #expect(cache.content == CurrencyCacheContent(codes: [], updatedAt: nil))
    }

    /// 驗證固定匯率沒有請求的基準幣別時和後端一樣是解析失敗
    ///
    /// - Throws: 沒有丟出錯誤時由 `#require` 丟出
    @Test("沒有請求的基準幣別時是解析失敗")
    func exchangeRateService_沒有這個基準幣別_解析失敗() async throws {
        // Given
        let service = AppPlatform(
            configuration: BLUITestConfiguration(arguments: ["-BLUITest"])
        ).exchangeRateService
        var actualError: APIError?

        // When
        do {
            _ = try await service.fetchLatest(CurrencyCode(rawValue: "XXX"))
        } catch {
            actualError = error
        }

        // Then
        #expect(ParityNetworkFailure(try #require(actualError)).kind == .decoding)
    }

    /// 驗證要求匯率讀取失敗時讀取失敗，沒有指定秒數就不等待
    @Test("要求匯率讀取失敗時讀取失敗")
    func exchangeRateService_要求匯率讀取失敗_讀取失敗() async {
        // Given
        let service = AppPlatform(
            configuration: BLUITestConfiguration(
                arguments: ["-BLUITest", "-BLUITestLoadFailure", "exchangeRatesDelayed"]
            )
        ).exchangeRateService

        // When / Then
        await #expect(throws: APIError.self) {
            _ = try await service.fetchLatest(.twd)
        }
    }

    // spectra-scenario: ui-test-launch-harness / Opening the AI summary in a UI test
    /// 驗證後端替身發放固定的假憑證與三個模型的選單，不連網也不需要設定後端主機名稱
    ///
    /// - Throws: 取得憑證或選單的請求被取消，或選單沒有任何供應商時丟出錯誤
    @Test("後端替身發放假憑證與三個模型的選單")
    func backendClient_預設的UI測試_發放假憑證與選單() async throws {
        // Given
        let platform = AppPlatform(configuration: BLUITestConfiguration(arguments: ["-BLUITest"]))
        let client = platform.backendClient
        let provider = SharedBackendAIProvider(makeClient: { client })

        // When
        let credentialResult = try await provider.issueCredential(providerId: "anthropic")
        let menuResult = try await provider.fetchModelMenu()

        // Then
        guard case .issued(let issued) = credentialResult.sealedType(),
              case .success(let menu) = menuResult.sealedType() else {
            Issue.record("沒有取得假憑證或選單")
            return
        }
        let credential = issued.value.credential
        let menuProvider = try #require(menu.value.providers.first)
        #expect(credential.type == "access_token")
        #expect(credential.secret.reveal() == "ui-test-fake-credential")
        #expect(menu.value.providers.count == 1)
        #expect(menuProvider.id == "anthropic")
        #expect(menuProvider.defaultModel == "claude-sonnet-5-6")
        #expect(
            menuProvider.models.map(\.id)
                == ["claude-haiku-5-5", "claude-sonnet-5-6", "claude-opus-5-6"]
        )
    }

    /// 驗證要求模型選單讀取失敗時只有選單失敗，憑證仍然可以取得
    ///
    /// - Throws: 取得憑證或選單的請求被取消時丟出錯誤
    @Test("要求模型選單讀取失敗時只有選單失敗")
    func backendClient_要求選單讀取失敗_只有選單失敗() async throws {
        // Given
        let platform = AppPlatform(
            configuration: BLUITestConfiguration(
                arguments: ["-BLUITest", "-BLUITestLoadFailure", "aiModels"]
            )
        )
        let client = platform.backendClient
        let provider = SharedBackendAIProvider(makeClient: { client })

        // When
        let credentialResult = try await provider.issueCredential(providerId: "anthropic")
        let menuResult = try await provider.fetchModelMenu()

        // Then
        guard case .issued = credentialResult.sealedType(),
              case .failed(let failed) = menuResult.sealedType() else {
            Issue.record("憑證沒有取得，或選單沒有失敗")
            return
        }
        #expect(NetworkFailureTestSupport().label(of: failed.value.failure) == "transport")
    }

    /// 驗證要求只有第一次取得選單失敗時，第二次就取得選單
    ///
    /// - Throws: 取得選單的請求被取消時丟出錯誤
    @Test("要求只有第一次取得選單失敗時第二次成功")
    func backendClient_要求第一次選單讀取失敗_第二次取得選單() async throws {
        // Given
        let platform = AppPlatform(
            configuration: BLUITestConfiguration(
                arguments: ["-BLUITest", "-BLUITestLoadFailure", "aiModelsFirstReadOnly"]
            )
        )
        let client = platform.backendClient
        let provider = SharedBackendAIProvider(makeClient: { client })

        // When
        let firstResult = try await provider.fetchModelMenu()
        let secondResult = try await provider.fetchModelMenu()

        // Then
        guard case .failed = firstResult.sealedType(),
              case .success = secondResult.sealedType() else {
            Issue.record("第一次沒有失敗，或第二次沒有取得選單")
            return
        }
    }
}

#endif
