//
//  LedgerFailureViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2027/1/2.
//

import BuyLedgerShared
import BuyLedgerSharedCapabilities
import BuyLedgerSharedData
import BuyLedgerSharedPresentation

/// 帳本不能使用時的畫面顯示的值
struct LedgerFailureViewState: Equatable, Sendable {

    // MARK: - Properties

    /// 不能使用的原因
    var reason: Reason

    /// 可以選的處置，依畫面順序
    var actions: [Action]

    /// 使用者已經確認移開，但帳本還在原本的位置
    var hasUnfinishedMove = false

    /// 上一次選的處置是否沒有做完
    var hasFailedResolution = false

    /// 上一次選的處置是否因為沒有通過驗證而沒有執行
    var hasFailedUnlock = false

    /// 沒有通過驗證是不是因為裝置沒有設定密碼
    var isScreenLockMissing = false

    /// 是否正在執行處置，執行期間不能再選
    var isResolving = false

    /// 是否正在詢問要不要從空白帳本開始
    var isConfirming = false
}

// MARK: - Init

extension LedgerFailureViewState {

    /// 由共用模組的處置畫面建立；讀不懂原因時當成這次打不開，不會提到帳本毀損或不見
    ///
    /// - Parameters:
    ///   - prompt: 共用模組的處置畫面
    ///   - isScreenLockMissing: 上一次驗證時裝置是否沒有設定密碼
    ///   - reader: 記下讀不懂的欄位
    @MainActor
    init(
        _ prompt: SharedPresentation.session.LaunchPhase.NeedsResolution,
        isScreenLockMissing: Bool,
        reader: SharedFieldReader
    ) {
        let details = prompt.details
        let failure = decodeLaunchFailure(explanation: details.explanation)
        if failure == nil {
            reader.reportUnreadable("explanation")
        }

        self.init(
            reason: failure.map { Reason($0.reason) } ?? .unreadable,
            actions: details.resolutions.compactMap { option in
                let resolution = SharedData.LaunchResolution.Companion.shared.find(
                    code: option.code
                )
                guard let resolution else {
                    reader.reportUnreadable("resolutions")
                    return nil
                }

                return Action(resolution)
            },
            hasUnfinishedMove: failure?.hasUnfinishedMove ?? false,
            hasFailedResolution: details.hasFailedResolution,
            hasFailedUnlock: prompt.hasFailedUnlock,
            isScreenLockMissing: prompt.hasFailedUnlock && isScreenLockMissing,
            isResolving: prompt.resolvingCode != nil,
            isConfirming: prompt.confirmation != nil
        )
    }
}

// MARK: - Nested Types

extension LedgerFailureViewState {

    /// 帳本不能使用的原因
    enum Reason: CaseIterable, Sendable {

        /// 這次打不開，或沒有檢查完
        case unreadable

        /// 由較新版本的 App 寫入
        case newerSchema

        /// 檔案毀損，或原本的內容不見了
        case damaged

        /// 連續多次在開啟途中結束，所以這次不自動開啟
        case openingInterrupted

        /// 沒有更新成這個版本的格式
        case notUpgraded

        /// 以前使用過的帳本不見了
        case missing

        /// 沒有帳本，也建立不出新的
        case notCreated
    }

    /// 可以選的處置
    enum Action: Sendable {

        /// 再試一次
        case retry

        /// 移開目前的帳本，從空白帳本開始
        case moveAside

        /// 沒有帳本可以移開，直接從空白帳本開始
        case startEmpty
    }
}

private extension LedgerFailureViewState.Reason {

    /// 由共用模組的原因建立
    ///
    /// - Parameter reason: 共用模組的原因
    init(_ reason: SharedData.LaunchFailureReason) {
        self = switch reason {
        // 寫不進啟動紀錄時也是這次先不開啟，清出空間後再試
        case .UNREADABLE, .RECORD_NOT_WRITTEN: .unreadable
        case .NEWER_SCHEMA: .newerSchema
        case .DAMAGED: .damaged
        case .OPENING_INTERRUPTED: .openingInterrupted
        case .NOT_UPGRADED: .notUpgraded
        case .MISSING: .missing
        case .NOT_CREATED: .notCreated
        }
    }
}

private extension LedgerFailureViewState.Action {

    /// 由共用模組的處置建立
    ///
    /// - Parameter resolution: 共用模組的處置
    init(_ resolution: SharedData.LaunchResolution) {
        self = switch resolution {
        case .RETRY: .retry
        case .MOVE_ASIDE: .moveAside
        case .START_EMPTY: .startEmpty
        }
    }
}

// MARK: - Computed Properties

extension LedgerFailureViewState.Action {

    /// 交給共用啟動階段的代碼
    var code: String {
        let resolution: SharedData.LaunchResolution = switch self {
        case .retry: .RETRY
        case .moveAside: .MOVE_ASIDE
        case .startEmpty: .START_EMPTY
        }
        return resolution.code
    }
}
