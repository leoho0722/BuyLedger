//
//  SignificantTimeChangeService.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/3.
//

import Foundation
import os
import UIKit

/// 系統重大時間變更的監聽入口，共用模組在跨日或校時後據此更新日期；`init(notificationCenter:)` 建立正式實作
struct SignificantTimeChangeService: Sendable {

    // MARK: - Properties

    /// 訂閱系統重大時間變更，取消串流時停止接收
    ///
    /// - Returns: 每次重大時間變更產生一個元素的串流
    var changes: Changes
}

// MARK: - Init

extension SignificantTimeChangeService {

    /// 建立正式實作，監聽系統重大時間變更，取消串流時自動停止接收
    ///
    /// - Parameter notificationCenter: 收系統通知的通知中心
    init(notificationCenter: NotificationCenter) {
        self.init(
            changes: {
                AsyncStream { continuation in
                    // 需同步回傳 `AsyncStream`，改用 `notifications(named:)` 得另開非結構化 `Task` 轉送
                    let observer = OSAllocatedUnfairLock(
                        uncheckedState: notificationCenter.addObserver(
                            forName: UIApplication.significantTimeChangeNotification,
                            object: nil,
                            queue: nil
                        ) { _ in
                            continuation.yield(())
                        }
                    )
                    continuation.onTermination = { _ in
                        observer.withLockUnchecked {
                            notificationCenter.removeObserver($0)
                        }
                    }
                }
            }
        )
    }
}

// MARK: - Nested Types

extension SignificantTimeChangeService {

    /// `changes` 的函式型別
    typealias Changes = @Sendable () -> AsyncStream<Void>
}

// MARK: - Computed Properties

#if DEBUG

extension SignificantTimeChangeService {

    /// Preview 使用立即結束的串流，在正式 App 中誤用時偵錯版會立刻中止
    static var previewValue: Self {
        assert(
            RuntimeEnvironment().allowsPreviewStub,
            "SignificantTimeChangeService.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(
            changes: {
                AsyncStream {
                    $0.finish()
                }
            }
        )
    }
}

#endif
