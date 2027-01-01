//
//  TelemetryService.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/28.
//

import Foundation

/// 依使用者的同意開關 Firebase 遙測資料的收集，並送出資料遷移的摘要；`init(client:)` 建立正式實作
///
/// SDK 會保存執行期的開關而且優先於 Info.plist，所以每次啟動都要依使用者的選擇重新套用
struct TelemetryService: Sendable {

    // MARK: - Properties

    /// 沒有同意時，不讓先前留在裝置上的紀錄傳出；啟動時最先呼叫
    ///
    /// - Note: 佇列在 SDK 載入後不到一秒就會送出，舊的當機紀錄則在 `FirebaseApp.configure()` 時排入傳送
    var discardStoredRecords: DiscardStoredRecords

    /// 設定 Performance 要不要自動量測
    ///
    /// - Note: 必須在 `FirebaseApp.configure()` 之前呼叫，之後就關不掉自動量測
    var prepareCollection: PrepareCollection

    /// 開關 Analytics、Crashlytics 與 Performance 的資料收集，立即生效；關閉時刪除還沒傳出的紀錄
    var setCollectionAllowed: SetCollectionAllowed

    /// 記錄一件資料遷移工作的摘要；使用者沒有同意時不記錄
    var recordMigrationSummary: RecordMigrationSummary
}

// MARK: - Init

extension TelemetryService {

    /// 建立正式實作，兩個開關的操作都會設定 Performance
    ///
    /// - Parameter client: Firebase 遙測的操作
    init(client: FirebaseTelemetryClient) {
        self.init(
            discardStoredRecords: {
                // SDK 保存的「開啟」優先於 Info.plist，留著會在初始化時就傳出先前的當機紀錄
                client.removeStoredCrashSettings()
                client.removeQueuedRecords()
            },
            prepareCollection: { client.setPerformanceCollection($0) },
            setCollectionAllowed: { isAllowed in
                client.setAnalyticsCollection(isAllowed)
                client.setCrashCollection(isAllowed)
                client.setPerformanceCollection(isAllowed)
                guard !isAllowed else {
                    return
                }

                // 收集關閉時當機仍會寫在裝置上，之後同意就會一起送出；Analytics 保存的紀錄與佇列不看開關就會送出
                client.deleteUsageRecords()
                client.deleteUnsentCrashReports()
                client.removeQueuedRecords()
            },
            recordMigrationSummary: { summary in
                guard client.isCrashCollectionEnabled() else {
                    return
                }

                // Crashlytics 依 domain 與 code 分組，不同的工作與結果分開顯示
                let error = NSError(
                    domain: "BuyLedger.\(summary.groupName)",
                    code: 0,
                    userInfo: summary.telemetryValues
                )
                client.recordCrashError(error)
            }
        )
    }
}

// MARK: - Nested Types

extension TelemetryService {

    /// `discardStoredRecords` 的函式型別
    typealias DiscardStoredRecords = @Sendable () -> Void

    /// `prepareCollection` 的函式型別
    ///
    /// - Parameter isAllowed: 使用者是否同意收集
    typealias PrepareCollection = @Sendable (_ isAllowed: Bool) -> Void

    /// `setCollectionAllowed` 的函式型別
    ///
    /// - Parameter isAllowed: 使用者是否同意收集
    typealias SetCollectionAllowed = @Sendable (_ isAllowed: Bool) -> Void

    /// `recordMigrationSummary` 的函式型別
    ///
    /// - Parameter summary: 不含個人內容的摘要
    typealias RecordMigrationSummary = @Sendable (_ summary: MigrationSummary) -> Void
}

// MARK: - Computed Properties

#if DEBUG

extension TelemetryService {

    /// 不送出遙測資料的替身，供 Preview 與 UI 測試使用；在正式 App 中誤用時偵錯版會立刻中止
    static var previewValue: Self {
        assert(
            RuntimeEnvironment().allowsPreviewStub,
            "TelemetryService.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(
            discardStoredRecords: {},
            prepareCollection: { _ in },
            setCollectionAllowed: { _ in },
            recordMigrationSummary: { _ in }
        )
    }
}

#endif
