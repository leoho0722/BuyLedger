//
//  AppCheckTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation

@testable import BuyLedger

/// 建立 App Check 的錯誤與固定答覆，測試不向 Firebase 要求 token
///
/// - Note: 錯誤的 `domain` 與代碼直接寫出，SDK 改了它們時測試會失敗
enum AppCheckTestSupport {

    // MARK: - Properties

    /// 測試使用的假 token，搜尋錯誤與 log 時用它確認沒有外流
    static let token = "fake-app-check-token"
}

// MARK: - Nested Types

extension AppCheckTestSupport {

    /// App Check 的錯誤代碼
    enum ErrorCode: Int, CaseIterable {

        /// 原因不明
        case unknown = 0

        /// 連不上 App Check 的伺服器
        case serverUnreachable = 1

        /// 專案設定不正確
        case invalidConfiguration = 2

        /// 讀寫鑰匙圈失敗
        case keychain = 3

        /// 裝置不支援驗證
        case unsupported = 4
    }
}

// MARK: - Internal Method

extension AppCheckTestSupport {

    /// 建立 App Check 回報的錯誤
    ///
    /// - Parameter code: 錯誤代碼
    /// - Returns: 和 SDK 相同 `domain` 的錯誤
    static func makeError(code: ErrorCode) -> NSError {
        NSError(domain: "com.firebase.appCheck", code: code.rawValue)
    }

    /// 建立每次都立刻給出假 token 的來源
    ///
    /// - Parameter requests: 依序記錄要求的 token 種類
    /// - Returns: 不會失敗的 token 來源
    static func makeTokenSource(
        recording requests: LockedValue<[AppCheckTokenRequest]> = LockedValue([])
    ) -> AppCheckTokenSource {
        AppCheckTokenSource(clock: ManualClock()) { request, completion in
            requests.withValue { $0.append(request) }
            completion(.success(Self.token))
        }
    }
}
