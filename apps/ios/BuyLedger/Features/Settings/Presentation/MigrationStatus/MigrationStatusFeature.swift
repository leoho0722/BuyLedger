//
//  MigrationStatusFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import ComposableArchitecture
import Foundation

/// 資料遷移狀態頁：顯示引擎目前的狀態，每個按鈕都只送出請求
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

        /// 收到目前狀態的時間，用來計算雙重儲存進行的天數
        var receivedAt: Date?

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

            case .notOpened, .newerSchema, .unopenable, .unreadable:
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

            case .notOpened, .newerSchema, .unopenable, .unreadable, nil:
                .unavailable
            }
        }

        /// 雙重儲存與比對的統計，還沒開始或讀不到時為 `nil`
        var shadow: ShadowStatistics? {
            guard let shadow = report?.ledger.status?.shadow, shadow.startedAt != nil else {
                return nil
            }
            return shadow
        }

        /// 雙重儲存進行的整天數，還沒開始時為 `nil`
        var shadowDayCount: Int? {
            receivedAt.flatMap { shadow?.elapsedDays(at: $0) }
        }

        /// 有照片在兩個資料庫都找不到的訂單編號，以共用資料庫為主時才有
        var orderIDsMissingPhotos: [String] {
            guard primaryStore == .shared else {
                return []
            }
            return report?.ledger.status?.orderIDsMissingPhotos ?? []
        }

        /// 最近一次更新 SwiftData 的結果，沒有更新過時為 `nil`
        var lastAlignment: SharedLedgerStatus.Alignment? {
            report?.ledger.status?.lastAlignment
        }

        /// 公式對照的統計，雙重儲存開始之後才有
        var formula: FormulaCheckStatistics? {
            shadow == nil ? nil : report?.ledger.status?.formula
        }

        /// 使用中的資料庫，還沒讀出時為 `nil`
        var primaryStore: MigrationPrimaryStore? {
            report?.primary.store
        }

        /// 每次儲存是否也寫入另一個資料庫，並且每天比對；還沒讀出時為 `false`
        var isDualSaving: Bool {
            switch primaryStore {
            case .shared:
                report?.primary.writeBack == .active

            case .swiftData:
                mode == .imported || mode == .comparing

            case nil:
                false
            }
        }

        /// 能不能要求比對或對照；其他模式下引擎不會執行
        var isCheckAvailable: Bool {
            switch mode {
            case .imported, .comparing, .sharedPrimary, .needsAttention(.photosMissing):
                true

            case .notImported, .importing, .needsAttention, nil:
                false
            }
        }

        /// 能不能要求重新檢查；SwiftData 打不開時，要重新啟動才會再開啟它
        var isRecheckAvailable: Bool {
            mode?.attentionReason != nil && report?.primary.writeBack != .unavailable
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

            /// SwiftData 的筆數，讀不出來時為 `nil`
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
        /// - Parameter action: 畫面出現，或要求檢查、比對與對照
        case view(View)

        /// 引擎回報的狀態
        ///
        /// - Parameter status: 目前的狀態
        case statusReceived(MigrationStatus)

        /// 狀態頁畫面事件
        @CasePathable
        enum View {

            /// 畫面出現時要求重新讀出內容，並開始接收狀態
            case task

            /// 使用者要求重新檢查
            case recheckButtonTapped

            /// 使用者要求立刻比對兩個資料庫
            case compareButtonTapped

            /// 使用者要求立刻對照公式
            case checkFormulasButtonTapped
        }
    }

    // MARK: - Dependencies

    /// 資料遷移的操作
    @Dependency(\.migrationService) private var migrationService

    /// 目前時間
    @Dependency(\.date) private var date

    // MARK: - Body

    /// 只負責組合 reducer，狀態頁自己的邏輯在 `core(state:action:)`
    var body: some ReducerOf<Self> {
        Reduce(core)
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
                migrationService.send(.refreshReport)
                for await status in migrationService.statuses() {
                    await send(.statusReceived(status))
                }
            }

        case .view(.recheckButtonTapped):
            return sendRequest(.recheck)

        case .view(.compareButtonTapped):
            return sendRequest(.compareStores)

        case .view(.checkFormulasButtonTapped):
            return sendRequest(.checkFormulas)

        case .statusReceived(let status):
            state.mode = status.mode
            state.report = status.report
            state.receivedAt = date.now
            return .none
        }
    }

    /// 把一件工作交給引擎，不等它做完
    ///
    /// - Parameter request: 要執行的工作
    /// - Returns: 送出請求的 Effect
    func sendRequest(_ request: MigrationRequest) -> Effect<Action> {
        .run { [migrationService] _ in
            migrationService.send(request)
        }
    }
}
