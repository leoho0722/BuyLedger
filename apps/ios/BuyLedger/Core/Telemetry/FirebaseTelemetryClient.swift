//
//  FirebaseTelemetryClient.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/27.
//

import FirebaseAnalytics
import FirebaseCrashlytics
import FirebasePerformance
import Foundation
import os

/// Firebase 遙測 SDK 的開關與記錄操作；什麼時候可以呼叫由 `TelemetryService` 與 `CrashDiagnosticsClient` 決定
struct FirebaseTelemetryClient: Sendable {

    // MARK: - Properties

    /// 開關 Analytics 的資料收集
    var setAnalyticsCollection: SetCollection

    /// 開關 Performance 的自動量測與資料收集
    ///
    /// 初始化之後關閉時，自動量測到下次啟動才停止，在那之前量到的內容由資料收集的開關丟棄
    var setPerformanceCollection: SetCollection

    /// 開關 Crashlytics 的資料收集，SDK 會把這個值保存在裝置上
    var setCrashCollection: SetCollection

    /// 刪除 Analytics 留在裝置上的紀錄，並換掉它給這個 App 的識別碼；收集關閉時也有效
    ///
    /// - Note: 只在 `FirebaseApp.configure()` 之後呼叫才有效
    var deleteUsageRecords: @Sendable () -> Void

    /// 讀取 Crashlytics 目前是否收集
    var isCrashCollectionEnabled: @Sendable () -> Bool

    /// 刪除裝置上還沒開始傳送的當機紀錄；初始化時收集是開啟的就刪不掉，因為 SDK 已經排入傳送
    var deleteUnsentCrashReports: @Sendable () -> Void

    /// 刪除 Crashlytics 保存的收集開關，讓它回到 Info.plist 的預設值
    ///
    /// - Note: 只在 `FirebaseApp.configure()` 之前呼叫才有效，SDK 初始化時就讀取
    var removeStoredCrashSettings: @Sendable () -> Void

    /// 刪除 Firebase 共用的傳送佇列；佇列在 SDK 載入後就會自己送出，不看收集的開關，也不等初始化
    ///
    /// - Note: 任何時候都可以刪除，SDK 寫入時會重新建立目錄；正在傳送的紀錄攔不回來
    var removeQueuedRecords: @Sendable () -> Void

    /// 記錄一個不影響執行的錯誤
    var recordCrashError: @Sendable (_ error: any Error) -> Void

    /// 記錄一行訊息，隨下一份當機紀錄送出
    var logCrashMessage: @Sendable (_ message: String) -> Void
}

// MARK: - Init

extension FirebaseTelemetryClient {

    /// 建立正式 App 的實作，直接呼叫 Firebase
    init() {
        let storedFiles = StoredFiles()
        self.init(
            setAnalyticsCollection: { Analytics.setAnalyticsCollectionEnabled($0) },
            setPerformanceCollection: { isEnabled in
                let performance = Performance.sharedInstance()
                performance.isInstrumentationEnabled = isEnabled
                performance.isDataCollectionEnabled = isEnabled
            },
            setCrashCollection: { Crashlytics.crashlytics().setCrashlyticsCollectionEnabled($0) },
            deleteUsageRecords: { Analytics.resetAnalyticsData() },
            isCrashCollectionEnabled: { Crashlytics.crashlytics().isCrashlyticsCollectionEnabled() },
            deleteUnsentCrashReports: { Crashlytics.crashlytics().deleteUnsentReports() },
            removeStoredCrashSettings: { storedFiles.removeCrashSettings() },
            removeQueuedRecords: { storedFiles.removeQueuedRecords() },
            recordCrashError: { Crashlytics.crashlytics().record(error: $0) },
            logCrashMessage: { Crashlytics.crashlytics().log($0) }
        )
    }
}

// MARK: - Nested Types

extension FirebaseTelemetryClient {

    /// 開關資料收集的函式型別
    ///
    /// - Parameter isEnabled: 是否收集
    typealias SetCollection = @Sendable (_ isEnabled: Bool) -> Void

    /// Firebase 留在裝置上的檔案；位置由 SDK 決定，升級 SDK 後改變時測試會失敗
    struct StoredFiles: Sendable {

        /// Crashlytics 保存收集開關的檔案
        let crashSettingsFileURL = URL.applicationSupportDirectory
            .appending(path: "com.crashlytics", directoryHint: .isDirectory)
            .appending(path: "CLSUserDefaults.plist", directoryHint: .notDirectory)

        /// Firebase 各產品共用的傳送佇列
        let queuedRecordsDirectoryURL = URL.cachesDirectory
            .appending(path: "google-sdks-events", directoryHint: .isDirectory)

        /// 刪除 Crashlytics 保存的收集開關
        func removeCrashSettings() {
            remove(crashSettingsFileURL)
        }

        /// 刪除傳送佇列
        func removeQueuedRecords() {
            remove(queuedRecordsDirectoryURL)
        }

        /// 刪除一個檔案或目錄；刪不掉時只留下 log
        ///
        /// - Parameter url: 要刪除的位置，不存在時不用做任何事
        private func remove(_ url: URL) {
            do {
                try FileManager.default.removeItem(at: url)
            } catch CocoaError.fileNoSuchFile {
                // 從未寫入過，或已經刪除
            } catch {
                let fileName = url.lastPathComponent
                // 遙測的日誌只留在裝置上
                let logger = Logger(
                    subsystem: Bundle.main.bundleIdentifier ?? "BuyLedger",
                    category: "Telemetry"
                )
                logger.error("刪不掉 \(fileName)：\(error)")
            }
        }
    }
}
