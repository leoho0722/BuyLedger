//
//  DependencyValues+BLUITestOverrides.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/7/24.
//

#if DEBUG

import Dependencies
import Foundation
import SwiftData
import UIKit

// MARK: - Internal Method

extension DependencyValues {

    /// 依 UI 測試設定覆寫資料庫、時間與外部服務；讀寫資料庫的三個 Service 等遷移組好之後再覆寫
    ///
    /// - Parameters:
    ///   - configuration: 由啟動參數解析出的 UI 測試設定
    ///   - container: 已注入種子的 UI 測試 ``ModelContainer``
    ///   - storeLocation: UI 測試 store 的隔離位置
    mutating func applyUITestOverrides(
        _ configuration: BLUITestConfiguration,
        container: ModelContainer,
        storeLocation: BuyLedgerDatabase.StoreLocation
    ) {
        // 沒有測試參數時不替換正式依賴
        guard configuration.isEnabled else {
            return
        }

        let utc = TimeZone.gmt
        // 固定 Gregorian／UTC，避免日期分組受執行環境影響
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        self.date = .constant(configuration.referenceDate)
        self.calendar = calendar
        self.timeZone = utc
        self.uuid = .incrementing

        let database = BuyLedgerDatabase(modelContainer: container, storeLocation: storeLocation)
        self.buyLedgerDatabase = database
        self.currencyMetadataService = makeCurrencyMetadataService(
            configuration,
            database: database
        )

        self.photoService = makePhotoService()

        // UI 測試只需模擬授權與拒絕
        let resolvedAccess: CalendarAccessResult
        if configuration.calendarAccess == .granted {
            resolvedAccess = .granted
        } else {
            resolvedAccess = .denied
        }
        self.calendarReminderService = CalendarReminderService(
            requestAccess: { resolvedAccess },
            addReminder: { _, _, _ in "ui-test-event-identifier" },
            removeReminder: { _ in }
        )

        self.biometricAuthService = makeBiometricAuthService(
            scenario: configuration.biometricScenario
        )
        self.openSettingsService = OpenSettingsService(
            open: {}
        )

        var exchangeRateService = ExchangeRateService(
            fetchLatest: { base throws(APIError) in
                // 固定表以 TWD 為基準，改用其他基準時整表除以該幣別的 TWD 匯率
                guard let baseRate = BLUITestStubs.twdBasedRates[base], baseRate > 0 else {
                    throw .apiError(code: "unsupported-base-\(base.rawValue)")
                }
                return FxRateSnapshot(
                    date: configuration.referenceDate,
                    base: base,
                    rates: BLUITestStubs.twdBasedRates.mapValues {
                        $0 / baseRate
                    }
                )
            }
        )
        if configuration.loadFailure == .exchangeRatesDelayed {
            exchangeRateService.fetchLatest = { _ throws(APIError) in
                if let readDelay = configuration.readDelay {
                    try? await Task.sleep(for: readDelay) // 失敗可忽略，因為取消延遲後仍回傳匯率失敗
                }
                throw .transport(
                    underlying: NSError(
                        domain: "com.leoho.BuyLedger.ui-test",
                        code: 3,
                        userInfo: [NSLocalizedDescriptionKey: "UI 測試注入的匯率讀取失敗"]
                    )
                )
            }
        }
        self.exchangeRateService = exchangeRateService
        // UI 測試模式沒有初始化 Firebase，不可呼叫正式的遙測
        self.telemetryService = .previewValue
        self.aiSummaryService = makeAISummaryService()
        // 兜底：上面兩個 Service 已不經過 HTTP，真的走到這裡代表有漏網的網路路徑
        self.httpClient = PreviewHTTPClient()

        applySettingsServiceOverride(configuration)
    }

    /// 以正式的組合建立訂單、開團與主檔的 Service，並依設定包裝讀寫失敗
    ///
    /// - Parameter configuration: UI 測試設定
    mutating func applyUITestLedgerServices(_ configuration: BLUITestConfiguration) {
        self.orderService = applyFailures(to: .liveValue, configuration)
        self.campaignService = applyFailures(to: .liveValue, configuration)
        self.lookupService = applyFailures(to: .liveValue, configuration)
    }
}

// MARK: - Private Method

private extension DependencyValues {

    /// 依設定包裝訂單的讀取或刪除失敗
    ///
    /// - Parameters:
    ///   - service: 正式的訂單 Service
    ///   - configuration: UI 測試設定
    /// - Returns: 已套用測試失敗設定的訂單 Service
    func applyFailures(
        to service: OrderService,
        _ configuration: BLUITestConfiguration
    ) -> OrderService {
        var orderService = service
        let baseFetch = orderService.fetchOrders

        switch configuration.loadFailure {
        case .orders:
            orderService.fetchOrders = { () throws(PersistenceError) in
                throw BLUITestErrorFactory.persistenceLoadFailed(source: .orders)
            }

        case .ordersFirstReadOnly:
            let gate = BLUITestFirstReadGate()
            orderService.fetchOrders = { () throws(PersistenceError) in
                if gate.consumeFailure() {
                    throw BLUITestErrorFactory.persistenceLoadFailed(source: .orders)
                }
                return try await baseFetch()
            }

        case .ordersDelayed:
            orderService.fetchOrders = { () throws(PersistenceError) in
                if let readDelay = configuration.readDelay {
                    try? await Task.sleep(for: readDelay) // 失敗可忽略，因為延遲被取消時仍回傳固定的失敗結果
                }
                throw BLUITestErrorFactory.persistenceLoadFailed(source: .orders)
            }

        case .none, .campaigns, .lookups, .exchangeRatesDelayed:
            break
        }

        if configuration.shouldFailOrderDeletion {
            orderService.removeOrder = { _ throws(PersistenceError) in
                throw BLUITestErrorFactory.persistenceSaveFailed()
            }
        }
        return orderService
    }

    /// 依設定包裝開團的讀寫失敗
    ///
    /// - Parameters:
    ///   - service: 正式的開團 Service
    ///   - configuration: UI 測試設定
    /// - Returns: 已套用測試失敗設定的開團 Service
    func applyFailures(
        to service: CampaignService,
        _ configuration: BLUITestConfiguration
    ) -> CampaignService {
        var campaignService = service

        if configuration.loadFailure == .campaigns {
            campaignService.fetchCampaigns = { () throws(PersistenceError) in
                throw BLUITestErrorFactory.persistenceLoadFailed(source: .campaigns)
            }
        }

        if configuration.shouldFailCampaignWrites {
            campaignService.saveCampaign = { _ throws(PersistenceError) in
                throw BLUITestErrorFactory.persistenceSaveFailed()
            }
            campaignService.removeCampaign = { _, _ throws(PersistenceError) in
                throw BLUITestErrorFactory.persistenceSaveFailed()
            }
            campaignService.renameCampaign = { _, _ throws(PersistenceError) in
                throw BLUITestErrorFactory.persistenceSaveFailed()
            }
        }

        // 提醒連結不受 `loadFailure` 影響：失敗情境要驗的是開團清單本身的錯誤畫面，
        // 故 `configuration.loadFailure == .campaigns` 時僅覆寫 `fetchCampaigns`，保留 live 的提醒操作
        return campaignService
    }

    /// 建立不開系統選擇器的照片 Service
    ///
    /// - Returns: 依選取數量回傳純色 JPEG 的 `PhotoService`
    func makePhotoService() -> PhotoService {
        let cache = BLUITestPhotoCache()

        return PhotoService(
            importPhotos: { items in
                guard !items.isEmpty else {
                    return PhotoImportResult(photos: [], failedCount: 0)
                }
                let photos = cache.resolvedPhotos {
                    let side: CGFloat = 240
                    let size = CGSize(width: side, height: side)
                    let renderer = UIGraphicsImageRenderer(size: size)

                    // 相鄰兩張使用不同顏色，讓 UI 測試能區分縮圖
                    return ([
                        .systemBlue,
                        .systemPink,
                        .systemGreen,
                        .systemOrange,
                    ] as [UIColor]).map { color in
                        renderer.jpegData(withCompressionQuality: 0.8) { context in
                            color.setFill()
                            context.fill(CGRect(origin: .zero, size: size))
                        }
                    }
                }
                guard !photos.isEmpty else {
                    return PhotoImportResult(photos: [], failedCount: 0)
                }
                return PhotoImportResult(
                    photos: items.indices.map {
                        photos[$0 % photos.count]
                    },
                    failedCount: 0
                )
            }
        )
    }

    /// 建立不彈出系統生物辨識提示的本機驗證 Service
    ///
    /// - Parameter scenario: 要模擬的驗證情境
    /// - Returns: 固定回傳測試用的生物辨識 Service
    func makeBiometricAuthService(scenario: BLUITestBiometricScenario) -> BiometricAuthService {
        BiometricAuthService(
            isAvailable: { true },
            authenticate: { _ in
                switch scenario {
                case .success:
                    return .success

                case .successDelayed:
                    // 讓 UI 測試先看到鎖定畫面，並在預設 8 秒的讀取延遲結束前解鎖
                    try? await Task.sleep(for: .seconds(4)) // 失敗可忽略，因為取消延遲後仍回傳成功
                    return .success

                case .failure:
                    // 讓 UI 測試觀察到重試的中間狀態
                    try? await Task.sleep(for: .seconds(3)) // 失敗可忽略，因為取消延遲後仍回傳失敗
                    return .failure
                }
            },
            biometryType: { .faceID }
        )
    }

    /// 建立回傳固定文字與測試金鑰的 AI 摘要 Service
    ///
    /// - Returns: 固定段落一次送完即結束的 AI 摘要 Service
    func makeAISummaryService() -> AISummaryService {
        AISummaryService(
            streamSummary: { _, _, _, _ in
                AsyncThrowingStream<String, any Error> { continuation in
                    for chunk in [
                        "## 商品明細總結\n\n",
                        "本批訂單以 3C 配件為主，重點如下：\n\n",
                        "- **熱門品項**：藍牙耳機 x3、保溫瓶 x2\n",
                        "- **金額區間**：單價集中在 NT$300–1,200\n",
                    ] {
                        continuation.yield(chunk)
                    }
                    continuation.finish()
                }
            },
            apiKey: { _ in BLUITestStubs.stubAPIKey }
        )
    }

    /// 將設定改存於記憶體，並依設定覆寫語言、預設幣別、月目標、AI 總結與 App 鎖定
    ///
    /// - Parameter configuration: UI 測試設定
    mutating func applySettingsServiceOverride(_ configuration: BLUITestConfiguration) {
        var snapshot = SettingsSnapshot.default

        // `language` 為 `nil` 代表不覆寫，沿用 `SettingsSnapshot` 的預設語言
        if let language = configuration.language {
            snapshot.language = AppLanguage(storedValue: language.rawValue)
        }

        if let code = configuration.defaultCurrencyCode {
            snapshot.defaultCurrency = CurrencyCode(rawValue: code)
        }

        if let goal = configuration.monthlyProfitGoalTWD {
            snapshot.monthlyProfitGoalTWD = Decimal(goal)
        }

        if configuration.shouldUseAISummary {
            snapshot.isAISummaryEnabled = true
        }

        if configuration.isAppLockEnabled {
            snapshot.isBiometricUnlockEnabled = true
        }

        self.settingsService = BLUITestSettingsStore.makeSettingsService(initial: snapshot)
    }
}

#endif
