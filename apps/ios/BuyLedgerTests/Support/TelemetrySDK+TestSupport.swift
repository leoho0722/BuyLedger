//
//  TelemetrySDK+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/27.
//

import Foundation

@testable import BuyLedger

// MARK: - Internal Method

extension TelemetrySDK {

    /// 建立只記錄呼叫順序的替身
    ///
    /// - Parameters:
    ///   - log: 記錄呼叫的位置
    ///   - isCrashCollectionEnabled: Crashlytics 目前是否收集
    /// - Returns: 不碰 Firebase 的替身
    static func recording(
        in log: EventLog,
        isCrashCollectionEnabled: Bool = false
    ) -> TelemetrySDK {
        TelemetrySDK(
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
