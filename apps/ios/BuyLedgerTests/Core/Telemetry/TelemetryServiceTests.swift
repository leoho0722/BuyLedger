//
//  TelemetryServiceTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/27.
//

import Foundation
import Testing

@testable import BuyLedger

/// 依使用者的選擇呼叫遙測 SDK 的單元測試
struct TelemetryServiceTests {

    // MARK: - Properties

    /// 記錄 SDK 的呼叫
    private let log = EventLog()
}

// MARK: - 初始化之前

extension TelemetryServiceTests {

    // spectra-scenario: telemetry-transparency / A version that collected before is updated
    /// 驗證先前的版本留下的「開啟」與傳送佇列都刪除，SDK 沒有紀錄可以傳出
    @Test("刪除先前留下的開關與佇列")
    func discardStoredRecords_先前收集過_刪除開關與佇列() {
        // Given
        let service = TelemetryService(client: makeRecordingClient())

        // When
        service.discardStoredRecords()

        // Then
        #expect(log.events == ["刪除保存的開關", "刪除佇列"])
    }

    /// 驗證初始化之前只設定自動量測，不碰先前的紀錄
    ///
    /// - Parameter isAllowed: 使用者是否同意收集
    @Test("初始化之前只設定自動量測", arguments: [true, false])
    func prepareCollection_同意與不同意_只設定自動量測(isAllowed: Bool) {
        // Given
        let service = TelemetryService(client: makeRecordingClient())

        // When
        service.prepareCollection(isAllowed)

        // Then
        #expect(log.events == ["Performance \(isAllowed)"])
    }
}

// MARK: - 開關收集

extension TelemetryServiceTests {

    // spectra-scenario: telemetry-transparency / Changing the choice in settings applies at once
    // spectra-scenario: telemetry-transparency / A version that collected before is updated
    /// 驗證關閉時三個 SDK 都先停止收集，再刪除使用紀錄、當機紀錄與佇列；再開啟時不刪除
    @Test("關閉再開啟，三個 SDK 都立即套用")
    func setCollectionAllowed_關閉再開啟_三個SDK都套用() {
        // Given
        let service = TelemetryService(client: makeRecordingClient())

        // When
        service.setCollectionAllowed(false)
        service.setCollectionAllowed(true)

        // Then
        #expect(
            log.events == [
                "Analytics false", "Crashlytics false", "Performance false",
                "刪除使用紀錄", "刪除當機紀錄", "刪除佇列",
                "Analytics true", "Crashlytics true", "Performance true",
            ]
        )
    }
}

// MARK: - 主動送出的紀錄

extension TelemetryServiceTests {

    // spectra-scenario: telemetry-transparency / Nothing is recorded without consent
    /// 驗證沒有在收集時，資料遷移的摘要與啟動診斷都不記錄
    ///
    /// - Parameter isEnabled: Crashlytics 目前是否收集
    @Test("沒有在收集時不記錄摘要與診斷訊息", arguments: [true, false])
    func record_依收集的開關_決定是否記錄(isEnabled: Bool) {
        // Given
        let client = makeRecordingClient(isCrashCollectionEnabled: isEnabled)
        let summary = MigrationSummary.switched(
            MigrationSwitchSummary(failure: nil, recordCounts: [:], duration: 1)
        )

        // When
        TelemetryService(client: client).recordMigrationSummary(summary)
        CrashDiagnosticsClient(client: client).record("打不開")

        // Then
        let expected = isEnabled ? ["錯誤 BuyLedger.\(summary.groupName)", "訊息 打不開"] : []
        #expect(log.events == expected)
    }
}

// MARK: - Private Method

private extension TelemetryServiceTests {

    /// 建立只記錄呼叫順序的替身
    ///
    /// - Parameter isCrashCollectionEnabled: Crashlytics 目前是否收集
    /// - Returns: 不碰 Firebase 的替身
    func makeRecordingClient(isCrashCollectionEnabled: Bool = false) -> FirebaseTelemetryClient {
        FirebaseTelemetryClient(
            setAnalyticsCollection: { log.append("Analytics \($0)") },
            setPerformanceCollection: { log.append("Performance \($0)") },
            setCrashCollection: { log.append("Crashlytics \($0)") },
            deleteUsageRecords: { log.append("刪除使用紀錄") },
            isCrashCollectionEnabled: { isCrashCollectionEnabled },
            deleteUnsentCrashReports: { log.append("刪除當機紀錄") },
            removeStoredCrashSettings: { log.append("刪除保存的開關") },
            removeQueuedRecords: { log.append("刪除佇列") },
            recordCrashError: { log.append("錯誤 \(($0 as NSError).domain)") },
            logCrashMessage: { log.append("訊息 \($0)") }
        )
    }
}
