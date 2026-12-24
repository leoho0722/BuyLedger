//
//  MigrationStatusFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import ComposableArchitecture

/// 資料遷移狀態頁：顯示引擎目前的模式與兩個資料庫的紀錄，重新檢查只送出請求
@Reducer
struct MigrationStatusFeature {

    // MARK: - State

    /// 狀態頁顯示的內容
    @ObservableState
    struct State: Equatable, Sendable {

        /// 遷移目前的模式，還沒收到時為 `nil`
        var mode: MigrationMode?

        /// 兩個資料庫的筆數與遷移紀錄，還沒讀出時為 `nil`
        var report: MigrationReport?

        /// 筆數區段的內容；匯入沒有完成時共用資料庫的筆數不是結果，不列出來
        var countsContent: SectionContent<RecordCount> {
            guard let report else {
                return .unavailable
            }

            var sharedCounts: [DatasetEntity: Int]?
            switch report.ledger {
            case .missing:
                return .empty

            case .readable(let status) where status.importCompletedAt != nil:
                sharedCounts = status.recordCounts

            case .readable:
                guard mode?.attentionReason != nil else {
                    return .empty
                }

            case .unopenable, .unreadable:
                break
            }

            return .items(
                DatasetEntity.allCases.map { entity in
                    RecordCount(
                        entity: entity,
                        legacyCount: report.legacyRecordCounts?[entity],
                        sharedCount: sharedCounts?[entity]
                    )
                }
            )
        }

        /// 問題區段的內容；讀不到共用資料庫時，不能說成沒有問題
        var issuesContent: SectionContent<MigrationIssue> {
            switch report?.ledger {
            case .missing:
                .empty

            case .readable(let status):
                status.issues.isEmpty ? .empty : .items(status.issues)

            case .unopenable, .unreadable, nil:
                .unavailable
            }
        }

        /// 狀態頁一個區段的內容
        enum SectionContent<Item: Equatable & Sendable>: Equatable, Sendable {

            /// 還沒讀出或讀不到
            case unavailable

            /// 讀得到，但沒有可以列出的項目
            case empty

            /// 有可以列出的項目
            ///
            /// - Parameter items: 要列出的項目
            case items([Item])
        }

        /// 一種紀錄在兩個資料庫的筆數
        struct RecordCount: Equatable, Sendable {

            /// 紀錄的種類
            let entity: DatasetEntity

            /// 現有資料的筆數，讀不出來時為 `nil`
            let legacyCount: Int?

            /// 共用資料庫的筆數，讀不出來或匯入沒有完成時為 `nil`
            let sharedCount: Int?
        }
    }

    // MARK: - Action

    /// 狀態頁事件
    enum Action {

        /// 使用者可直接操作的狀態頁事件
        ///
        /// - Parameter action: 畫面出現或要求重新檢查
        case view(View)

        /// 引擎回報的模式
        ///
        /// - Parameter mode: 目前的模式
        case modeReceived(MigrationMode)

        /// 讀出的筆數與遷移紀錄
        ///
        /// - Parameter report: 要顯示的內容
        case reportResponse(MigrationReport)

        /// 狀態頁畫面事件
        @CasePathable
        enum View {

            /// 畫面出現時開始接收模式
            case task

            /// 使用者要求重新檢查
            case recheckButtonTapped
        }
    }

    // MARK: - Dependencies

    /// 資料遷移的操作
    @Dependency(\.migrationService) private var migrationService

    // MARK: - Body

    /// 只負責組合 reducer，狀態頁自己的邏輯在 `core(state:action:)`
    var body: some ReducerOf<Self> {
        Reduce(core)
    }
}

// MARK: - Nested Types

extension MigrationStatusFeature {

    /// 狀態頁用來取代既有工作的取消識別
    private enum CancelID {

        /// 讀取筆數與遷移紀錄
        case report
    }
}

// MARK: - Private Method

private extension MigrationStatusFeature {

    /// 依收到的事件更新狀態頁，並回傳要執行的 Effect
    ///
    /// - Parameters:
    ///   - state: 目前的狀態頁內容，直接就地修改
    ///   - action: 這次收到的事件
    /// - Returns: 接下來要執行的 Effect，沒有就回 `.none`
    func core(state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case .view(.task):
            // 不取代前一次：iPad 兩個視窗都在顯示時，關掉其中一個不影響另一個
            return .run { [migrationService] send in
                for await mode in migrationService.modes() {
                    await send(.modeReceived(mode))
                }
            }

        case .view(.recheckButtonTapped):
            return .run { [migrationService] _ in
                migrationService.send(.recheck)
            }

        case .modeReceived(let mode):
            state.mode = mode
            // 匯入期間的筆數還會改變，等結束後再讀
            guard mode != .importing else {
                return .cancel(id: CancelID.report)
            }

            return .run { [migrationService] send in
                await send(.reportResponse(migrationService.report()))
            }
            .cancellable(id: CancelID.report, cancelInFlight: true)

        case .reportResponse(let report):
            state.report = report
            return .none
        }
    }
}
