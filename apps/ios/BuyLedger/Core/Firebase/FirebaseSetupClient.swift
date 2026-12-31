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

// MARK: - Computed Properties

#if DEBUG

extension FirebaseSetupClient {

    /// 不初始化 Firebase 的替身，供 Preview 與 UI 測試使用；在正式 App 中誤用時偵錯版會立刻中止
    static var previewValue: Self {
        assert(
            RuntimeEnvironment().allowsPreviewStub,
            "FirebaseSetupClient.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(installAppCheckProvider: {}, configureApp: {})
    }
}

#endif
