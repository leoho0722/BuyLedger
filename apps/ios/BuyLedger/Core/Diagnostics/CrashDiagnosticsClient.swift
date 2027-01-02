//
//  CrashDiagnosticsClient.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/7/26.
//

/// 將啟動診斷送往當機診斷服務的可替換介面
struct CrashDiagnosticsClient: Sendable {

    // MARK: - Properties

    /// 記錄不含使用者資料的啟動診斷訊息；使用者沒有同意收集時不記錄
    /// - Parameter message: 要送出的診斷訊息
    var record: @Sendable (_ message: String) -> Void
}

// MARK: - Init

extension CrashDiagnosticsClient {

    /// 建立正式實作
    ///
    /// - Parameter client: Firebase 遙測的操作
    init(client: FirebaseTelemetryClient) {
        self.init(
            record: { message in
                guard client.isCrashCollectionEnabled() else {
                    return
                }

                client.logCrashMessage(message)
            }
        )
    }
}

// MARK: - Computed Properties

#if DEBUG

extension CrashDiagnosticsClient {

    /// 不記錄任何訊息的替身，供 Preview 與 UI 測試使用；在正式 App 中誤用時偵錯版會立刻中止
    static var previewValue: Self {
        assert(
            RuntimeEnvironment().allowsPreviewStub,
            "CrashDiagnosticsClient.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(record: { _ in })
    }
}

#endif
