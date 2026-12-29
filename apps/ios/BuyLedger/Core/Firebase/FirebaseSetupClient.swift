//
//  FirebaseSetupClient.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/26.
//

import FirebaseAppCheck
import FirebaseCore

/// 啟動時設定 Firebase 的可替換介面
struct FirebaseSetupClient: Sendable {

    // MARK: - Properties

    /// 決定 App Check 向 Firebase 證明 App 沒有被改過的方式
    ///
    /// - Note: 必須在 `configureApp` 之前呼叫，之後設定不會生效
    var installAppCheckProvider: @Sendable () -> Void

    /// 以 `GoogleService-Info.plist` 初始化 Firebase
    var configureApp: @Sendable () -> Void
}

// MARK: - Init

extension FirebaseSetupClient {

    /// 建立正式 App 的實作：Release 使用 App Attest；Debug 使用除錯用的提供者，因為模擬器不支援 App Attest
    init() {
        self.init(
            installAppCheckProvider: {
#if DEBUG
                AppCheck.setAppCheckProviderFactory(AppCheckDebugProviderFactory())
#else
                AppCheck.setAppCheckProviderFactory(AppAttestProviderFactory())
#endif
            },
            configureApp: {
                FirebaseApp.configure()
            }
        )
    }
}

// MARK: - Properties

extension FirebaseSetupClient {

    /// UI 測試與 Preview 使用的空實作，不初始化 Firebase
    static let noop = FirebaseSetupClient(installAppCheckProvider: { }, configureApp: { })
}
