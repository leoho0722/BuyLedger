//
//  AppAttestProviderFactory.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/26.
//

import FirebaseAppCheck
import FirebaseCore
import Foundation

/// 讓 App Check 以 App Attest 取得 token；SDK 只附除錯用的工廠
final class AppAttestProviderFactory: NSObject, AppCheckProviderFactory {

    /// 建立 App Attest 的提供者
    ///
    /// - Parameter app: 已初始化的 Firebase App
    /// - Returns: 以 App Attest 驗證的提供者；Firebase 設定不完整時為 `nil`
    func createProvider(with app: FirebaseApp) -> (any AppCheckProvider)? {
        AppAttestProvider(app: app)
    }
}
