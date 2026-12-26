//
//  LaunchProgress.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 啟動準備的進度：遷移引擎的關卡，加上復原 SwiftData 的狀況
struct LaunchProgress: Equatable, Sendable {

    // MARK: - Properties

    /// 主內容能不能出現
    var gate: MigrationStatus.LaunchGate

    /// SwiftData 的資料是否已經匯入共用資料庫，主內容可以出現之後才有意義
    var isLegacyDataImported = false

    /// 復原 SwiftData 的狀況
    private(set) var recovery = Recovery.idle(failureReason: nil)
}

// MARK: - Nested Types

extension LaunchProgress {

    /// 復原 SwiftData 的狀況
    enum Recovery: Equatable, Sendable {

        /// 沒有在搬移檔案
        ///
        /// - Parameter failureReason: 上一次失敗的原因，沒有失敗過或已經取消時為 `nil`
        case idle(failureReason: String?)

        /// 正在搬移檔案，畫面保留上一次失敗的原因
        ///
        /// - Parameter failureReason: 上一次失敗的原因
        case moving(failureReason: String?)

        /// 檔案已經移到備份目錄，這次啟動不能再使用資料庫
        case completed
    }
}

// MARK: - Computed Properties

extension LaunchProgress {

    /// 交給共用模組的結果；搬移開始時不變，畫面才不會提早能再操作
    var outcome: LaunchOutcome {
        let failureReason: String?
        switch recovery {
        case .idle(let reason), .moving(let reason):
            failureReason = reason

        case .completed:
            return .relaunchRequired
        }

        switch gate {
        case .checking:
            return .preparing(isUpdatingData: false)

        case .preparing:
            return .preparing(isUpdatingData: true)

        case .blocked(let block):
            return .needsResolution(
                LaunchExplanation(block: block, recoveryFailureReason: failureReason)
            )

        case .legacyStoreUnavailable:
            return .needsResolution(
                LaunchExplanation(block: nil, recoveryFailureReason: failureReason)
            )

        case .ready:
            return .dataAvailable(isLegacyDataImported: isLegacyDataImported)
        }
    }
}

// MARK: - Internal Method

extension LaunchProgress {

    /// 開始搬移 SwiftData 的檔案；一次確認只能搬移一次
    ///
    /// - Parameter explanation: 使用者確認時畫面顯示的說明
    /// - Returns: 可以開始時為 `true`；正在搬移、已經搬完，或畫面的原因已經不同時為 `false`
    mutating func beginRecovery(for explanation: LaunchExplanation) -> Bool {
        guard case .idle(let failureReason) = recovery,
              case .needsResolution(let current) = outcome,
              current.block?.reason == explanation.block?.reason,
              current.selections.contains(.resolution(.recoverLegacyStore)) else {
            return false
        }

        recovery = .moving(failureReason: failureReason)
        return true
    }

    /// 記下搬移的結果
    ///
    /// - Parameter failureReason: 沒有搬完的原因，搬完時為 `nil`
    mutating func finishRecovery(failureReason: String?) {
        guard let failureReason else {
            recovery = .completed
            return
        }
        recovery = .idle(failureReason: failureReason)
    }

    /// 不再嘗試復原，回到原本的阻擋畫面；檔案已經搬走或正在搬移時沒有作用
    mutating func cancelRecovery() {
        guard case .idle = recovery else {
            return
        }
        recovery = .idle(failureReason: nil)
    }
}
