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
    /// - Parameter sdk: 遙測 SDK 的操作
    init(sdk: TelemetrySDK) {
        self.init(
            record: { message in
                guard sdk.isCrashCollectionEnabled() else {
                    return
                }

                sdk.logCrashMessage(message)
            }
        )
    }
}

// MARK: - Properties

extension CrashDiagnosticsClient {

    /// 測試與不需遙測的環境使用的空實作
    static let noop = CrashDiagnosticsClient { _ in }
}
