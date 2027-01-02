//
//  LedgerLaunchResult.swift
//  BuyLedger
//
//  Created by Leo Ho on 2027/1/2.
//

import BuyLedgerSharedCapabilities
import BuyLedgerSharedData

/// 啟動準備目前的結果
enum LedgerLaunchResult: Sendable {

    /// 還不知道帳本能不能使用
    ///
    /// - Parameter isResolving: 是否正在執行使用者選的處置，要顯示準備中的畫面
    case preparing(isResolving: Bool)

    /// 帳本可以使用
    ///
    /// - Parameter canDeleteLegacyFiles: 是否可以刪除舊版 App 留下的檔案
    case usable(canDeleteLegacyFiles: Bool)

    /// 帳本不能使用，由使用者決定
    ///
    /// - Parameter problem: 原因與處置的狀況
    case unusable(LedgerProblem)
}

// MARK: - Nested Types

extension LedgerLaunchResult {

    /// 帳本不能使用的原因與處置的狀況
    struct LedgerProblem: Sendable {

        /// 不能使用的原因；共用模組的列舉不是 `Sendable`，所以包起來保存
        private let reasonReference: KotlinReference<SharedData.LaunchFailureReason>

        /// 上一次選的處置是否沒有做完
        var hasFailedResolution = false

        /// 使用者已經確認移開，但帳本還在原本的位置
        var hasUnfinishedMove = false

        /// 不能使用的原因
        var reason: SharedData.LaunchFailureReason { reasonReference.object }

        /// 交給畫面解讀的文字，內容相同時文字也相同
        var explanation: String {
            SharedData.LaunchFailure(reason: reason, hasUnfinishedMove: hasUnfinishedMove).encode()
        }

        /// 指定原因，還沒有選過任何處置
        ///
        /// - Parameter reason: 不能使用的原因
        init(reason: SharedData.LaunchFailureReason) {
            reasonReference = KotlinReference(reason)
        }
    }
}

// MARK: - Computed Properties

extension LedgerLaunchResult {

    /// 對應的共用模組型別
    var sharedReadiness: any SharedCapabilities.LaunchReadiness {
        switch self {
        case .preparing(let isResolving):
            SharedCapabilities.LaunchReadiness.Preparing(isUpdatingData: isResolving)

        case .usable:
            SharedCapabilities.LaunchReadiness.DataAvailable(legacyData: .ABSENT)

        case .unusable(let problem):
            SharedCapabilities.LaunchReadiness.NeedsResolution(
                resolutions: problem.reason.choices.map(\.resolution).map {
                    SharedCapabilities.LaunchResolutionOption(
                        code: $0.code,
                        needsConfirmation: $0.startsEmptyLedger,
                        needsUnlock: $0.startsEmptyLedger
                    )
                },
                explanation: problem.explanation,
                hasFailedResolution: problem.hasFailedResolution,
                offersMigrationStatus: false,
                hidesContentWhileLocked: false
            )
        }
    }
}
