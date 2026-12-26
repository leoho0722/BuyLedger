//
//  LedgerBackgroundTime.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import UIKit

/// App 進入背景時向系統要執行時間，做完畫面啟動的寫入，以及還沒結束的重做寫入、比對與匯入
@MainActor
final class LedgerBackgroundTime {

    // MARK: - Properties

    /// 等到畫面啟動的寫入全部結束
    private let waitForCommits: WaitForCommits

    /// 等到資料遷移沒有還沒結束的工作；沒有遷移物件時為 `nil`
    private let waitUntilIdle: MigrationService.WaitUntilIdle?

    /// 向系統要時間，時間用完時呼叫收到的 closure
    private let beginTask: BeginTask

    /// 告訴系統已經不需要時間
    private let endTask: EndTask

    /// 目前要到的時間，沒有時為 `nil`
    private var currentTaskID: UIBackgroundTaskIdentifier?

    /// 等待期間又進入背景：回到前景時可能啟動了新的寫入，歸還之前要再等一輪
    private var needsAnotherRound = false

    // MARK: - Init

    /// 以等待方式與系統的操作建立
    ///
    /// - Parameters:
    ///   - waitForCommits: 等到畫面啟動的寫入全部結束
    ///   - waitUntilIdle: 等到資料遷移沒有還沒結束的工作；沒有遷移物件時傳 `nil`
    ///   - beginTask: 向系統要時間，預設使用 `UIApplication`
    ///   - endTask: 告訴系統已經不需要時間，預設使用 `UIApplication`
    init(
        waitForCommits: @escaping WaitForCommits,
        waitUntilIdle: MigrationService.WaitUntilIdle?,
        beginTask: @escaping BeginTask = { expirationHandler in
            UIApplication.shared.beginBackgroundTask(
                withName: "LedgerWork",
                expirationHandler: expirationHandler
            )
        },
        endTask: @escaping EndTask = { UIApplication.shared.endBackgroundTask($0) }
    ) {
        self.waitForCommits = waitForCommits
        self.waitUntilIdle = waitUntilIdle
        self.beginTask = beginTask
        self.endTask = endTask
    }
}

// MARK: - Nested Types

extension LedgerBackgroundTime {

    /// 等到畫面啟動的寫入全部結束
    typealias WaitForCommits = @Sendable () async -> Void

    /// 向系統要時間
    ///
    /// - Parameter expirationHandler: 時間用完時呼叫
    /// - Returns: 系統給的識別碼，要不到時為 `.invalid`
    typealias BeginTask = @MainActor (
        _ expirationHandler: @escaping @MainActor @Sendable () -> Void
    ) -> UIBackgroundTaskIdentifier

    /// 告訴系統已經不需要時間
    ///
    /// - Parameter taskID: 系統給的識別碼
    typealias EndTask = @MainActor (_ taskID: UIBackgroundTaskIdentifier) -> Void
}

// MARK: - Internal Method

extension LedgerBackgroundTime {

    /// 要一段時間，工作都結束或時間用完時歸還；已經要到時不重複要，只讓目前的等待再等一輪
    ///
    /// - Returns: 等到工作都結束並歸還時間的工作，這次沒有要到時間時為 `nil`
    @discardableResult
    func request() -> Task<Void, Never>? {
        guard currentTaskID == nil else {
            needsAnotherRound = true
            return nil
        }

        let taskID = beginTask { [weak self] in
            self?.finish()
        }
        guard taskID != .invalid else {
            return nil
        }

        currentTaskID = taskID
        return Task {
            repeat {
                needsAnotherRound = false
                // 寫入完成時寫回已經排好，所以先等寫入，再等資料遷移
                await waitForCommits()
                await waitUntilIdle?()
            } while currentTaskID == taskID && needsAnotherRound
            // 時間用完後又進入背景時，目前的已經是另一段，由它自己歸還
            if currentTaskID == taskID {
                finish()
            }
        }
    }
}

// MARK: - Private Method

private extension LedgerBackgroundTime {

    /// 歸還目前要到的時間
    func finish() {
        guard let taskID = currentTaskID else {
            return
        }
        currentTaskID = nil
        endTask(taskID)
    }
}
