//
//  LedgerLaunchProcedure.swift
//  BuyLedger
//
//  Created by Leo Ho on 2027/1/2.
//

import BuyLedgerSharedData
import Foundation

/// 啟動時開啟帳本的步驟，以及使用者在阻擋畫面選的處置；同一時間只能執行一個
struct LedgerLaunchProcedure: Sendable {

    // MARK: - Properties

    /// 對共用資料庫做的事
    let ledger: KotlinReference<any SharedData.LaunchLedger>

    /// 啟動紀錄
    let recordStore: LaunchRecordStore

    /// 舊版 App 留下的檔案
    let legacyFiles: LegacyStoreFiles

    /// 記下帳本不能使用的原因與錯誤的型別，內容不含路徑、錯誤的訊息與帳本的內容
    let reportFailure: ReportFailure
}

// MARK: - Nested Types

extension LedgerLaunchProcedure {

    /// 記下一次帳本不能使用
    typealias ReportFailure = @Sendable (String) -> Void
}

// MARK: - Computed Properties

private extension LedgerLaunchProcedure {

    /// 帳本不在時，是不是曾經有過；使用者同意從空白帳本開始之後不再算是遺失
    var isLedgerLost: Bool {
        let record = recordStore.record
        return !record.hasConfirmedEmptyLedger
            && (record.hasOpenedLedger || legacyFiles.mayExist)
    }
}

// MARK: - Internal Method

extension LedgerLaunchProcedure {

    /// 開始啟動準備
    ///
    /// - Returns: 帳本可以使用，或不能使用的原因
    /// - Throws: 被取消時丟出 `CancellationError`
    func start() async throws -> LedgerLaunchResult {
        try await openLedger()
    }

    /// 再試一次
    ///
    /// - Parameter problem: 使用者做選擇時的原因
    /// - Returns: 帳本可以使用，或不能使用的原因；原因和之前相同時標記為沒有做完
    /// - Throws: 被取消時丟出 `CancellationError`
    func retry(_ problem: LedgerLaunchResult.LedgerProblem) async throws -> LedgerLaunchResult {
        let result = try await openLedger()
        guard case .unusable(var newProblem) = result, newProblem.reason == problem.reason else {
            return result
        }

        newProblem.hasFailedResolution = true
        return .unusable(newProblem)
    }
}

// MARK: - Private Method

private extension LedgerLaunchProcedure {

    /// 開啟並檢查既有的帳本，通過後清理照片；第一次使用時建立
    ///
    /// - Returns: 帳本可以使用，或不能使用的原因；不能使用時不建立也不修改任何檔案
    /// - Throws: 被取消時丟出 `CancellationError`
    func openLedger() async throws -> LedgerLaunchResult {
        switch try await ledger.object.openAndCheck().sealedType() {
        case .usable:
            try await ledger.object.cleanUpPhotos()
            return makeUsable()

        case .missing:
            return isLedgerLost ? makeUnusable(.MISSING) : try await createLedger()

        case .failed(let failure):
            return makeUnusable(failure.value.reason, errorType: failure.value.errorType)
        }
    }

    /// 建立空的帳本
    ///
    /// - Returns: 帳本可以使用，或建立不出來
    /// - Throws: 被取消時丟出 `CancellationError`
    func createLedger() async throws -> LedgerLaunchResult {
        switch try await ledger.object.create().sealedType() {
        case .usable:
            makeUsable()

        case .missing:
            makeUnusable(.NOT_CREATED)

        case .failed(let failure):
            makeUnusable(failure.value.reason, errorType: failure.value.errorType)
        }
    }

    /// 記下開啟過帳本，再回報可以使用；寫不進去時照常使用
    ///
    /// - Returns: 帳本可以使用
    func makeUsable() -> LedgerLaunchResult {
        _ = recordStore.update {
            $0.hasOpenedLedger = true
            $0.hasConfirmedEmptyLedger = false
        }
        return .usable
    }

    /// 帳本不能使用，同時記下原因與錯誤的型別
    ///
    /// - Parameters:
    ///   - reason: 不能使用的原因
    ///   - errorType: 造成失敗的錯誤的型別名稱；沒有時為 `nil`
    /// - Returns: 帳本不能使用的結果
    func makeUnusable(
        _ reason: SharedData.LaunchFailureReason,
        errorType: String? = nil
    ) -> LedgerLaunchResult {
        let cause = [reason.description, errorType].compactMap(\.self).joined(separator: "，")
        reportFailure("帳本不能使用：\(cause)")
        return .unusable(LedgerLaunchResult.LedgerProblem(reason: reason))
    }
}
