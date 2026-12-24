//
//  TelemetryService.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/28.
//

import ComposableArchitecture
import FirebaseAnalytics
import FirebaseCrashlytics
import FirebasePerformance
import Foundation

/// 控制 Firebase 遙測資料的收集時機與範圍，並送出資料匯入的摘要
///
/// 正式實作在 `liveValue`、Preview 假資料在 `previewValue`、測試預設值在 `testValue`
struct TelemetryService: Sendable {

    // MARK: - Properties

    /// 啟用 Performance 的自動效能量測
    ///
    /// - Note: 必須在 `FirebaseApp.configure()` 之前呼叫，之後設定不會生效
    var enablePreInitializationCollection: EnablePreInitializationCollection

    /// 啟用 Analytics、Crashlytics 與 Performance 的資料收集
    var enableCollection: EnableCollection

    /// 記錄一次資料匯入的摘要
    var recordMigrationImport: RecordMigrationImport
}

// MARK: - Nested Types

extension TelemetryService {

    /// `enablePreInitializationCollection` 的函式型別
    typealias EnablePreInitializationCollection = @Sendable () -> Void

    /// `enableCollection` 的函式型別
    typealias EnableCollection = @Sendable () -> Void

    /// `recordMigrationImport` 的函式型別
    ///
    /// - Parameter summary: 不含個人內容的匯入摘要
    typealias RecordMigrationImport = @Sendable (_ summary: MigrationImportSummary) -> Void
}

// MARK: - DependencyKey

extension TelemetryService: DependencyKey {

    /// 直接設定各 Firebase SDK 的收集開關，Performance 在兩個操作都會開啟
    static var liveValue: Self {
        Self(
            enablePreInitializationCollection: { Self.enablePerformanceCollection() },
            enableCollection: {
                Analytics.setAnalyticsCollectionEnabled(true)
                Crashlytics.crashlytics().setCrashlyticsCollectionEnabled(true)
                Self.enablePerformanceCollection()
            },
            recordMigrationImport: { summary in
                // Crashlytics 依 domain 與 code 分組，不同的結果分開顯示
                let error = NSError(
                    domain: "BuyLedger.LegacyImport.\(summary.outcome.rawValue)",
                    code: 0,
                    userInfo: summary.telemetryValues
                )
                Crashlytics.crashlytics().record(error: error)
            }
        )
    }

    #if DEBUG

    /// Preview 不送出遙測資料；在正式 App 中誤用時偵錯版會立刻中止
    static var previewValue: Self {
        assert(
            RuntimeEnvironment.allowsPreviewStub,
            "TelemetryService.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(
            enablePreInitializationCollection: { },
            enableCollection: { },
            recordMigrationImport: { _ in }
        )
    }

    #endif

    /// 測試預設不觸碰 Firebase SDK，未覆寫時會回報未實作 issue
    static var testValue: Self {
        Self(
            enablePreInitializationCollection: unimplemented(
                "TelemetryService.enablePreInitializationCollection"
            ),
            enableCollection: unimplemented("TelemetryService.enableCollection"),
            recordMigrationImport: unimplemented("TelemetryService.recordMigrationImport")
        )
    }
}

// MARK: - Private Method

private extension TelemetryService {

    /// 開啟 Performance 的自動效能量測與資料收集
    static func enablePerformanceCollection() {
        let performance = Performance.sharedInstance()
        performance.isInstrumentationEnabled = true
        performance.isDataCollectionEnabled = true
    }
}

// MARK: - DependencyValues

extension DependencyValues {

    /// 供 App 啟動設定與資料遷移取得遙測操作
    var telemetryService: TelemetryService {
        get { self[TelemetryService.self] }
        set { self[TelemetryService.self] = newValue }
    }
}
