//
//  MigrationStatusModel.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Observation

/// 資料遷移狀態頁的模型：接收引擎目前的狀態，每個按鈕都只送出請求
@MainActor
@Observable
final class MigrationStatusModel {

    // MARK: - Properties

    /// 狀態頁顯示的值
    private(set) var viewState: MigrationStatusViewState

    /// 資料遷移的操作
    private let migrationService: MigrationService

    /// 取得目前時間
    private let now: @Sendable () -> Date

    // MARK: - Init

    /// 建立還沒開始接收狀態的模型
    ///
    /// - Parameters:
    ///   - viewState: 收到引擎的狀態之前顯示的值
    ///   - migrationService: 資料遷移的操作
    ///   - now: 取得目前時間
    init(
        viewState: MigrationStatusViewState,
        migrationService: MigrationService,
        now: @escaping @Sendable () -> Date
    ) {
        self.viewState = viewState
        self.migrationService = migrationService
        self.now = now
    }
}

// MARK: - Internal Method

extension MigrationStatusModel {

    /// 要求重新讀出內容，並持續接收狀態，直到呼叫的 `Task` 取消；取消不影響進行中的遷移
    func observe() async {
        migrationService.send(.refreshReport)
        for await status in migrationService.statuses() {
            viewState.receive(status, at: now())
        }
    }

    /// 要求重新檢查；阻擋時引擎只接受帶目前原因的動作，和阻擋畫面的重試是同一個流程
    func recheck() {
        guard let reason = viewState.blockReason else {
            migrationService.send(.recheck)
            return
        }
        migrationService.send(.resolveBlock(.retry, reason: reason))
    }

    /// 要求立刻比對兩個資料庫
    func compareStores() {
        migrationService.send(.compareStores)
    }

    /// 要求立刻對照兩邊的公式
    func checkFormulas() {
        migrationService.send(.checkFormulas)
    }
}

#if DEBUG

// MARK: - Init

extension MigrationStatusModel {

    /// 建立內容固定的模型，不會收到引擎的狀態，按鈕也沒有作用，供 Preview 與畫面快照使用
    ///
    /// - Parameter viewState: 固定顯示的值
    convenience init(fixed viewState: MigrationStatusViewState) {
        self.init(
            viewState: viewState,
            migrationService: MigrationService(
                prepare: {
                    AsyncStream {
                        $0.finish()
                    }
                },
                send: { _ in },
                statuses: {
                    AsyncStream {
                        $0.finish()
                    }
                },
                waitUntilIdle: {}
            ),
            now: { .distantPast }
        )
    }
}

#endif
