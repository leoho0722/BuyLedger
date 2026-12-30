//
//  SwitchProcedure.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import OSLog

/// 切換：匯入並確認兩邊相同之後，改以共用資料庫為主，SwiftData 就此退役
///
/// 狀態檔改寫之前中斷時，下次啟動重跑；執行期間兩個資料庫都不可以有其他寫入，所以只在主內容出現之前執行
struct SwitchProcedure: Sendable {

    // MARK: - Properties

    /// 遷移狀態檔
    let stateStore: MigrationStateStore

    /// 共用資料庫
    let ledger: SharedLedger

    /// 切換之後不用再保留的共用資料庫
    let preparer: LedgerPreparer

    /// 把 SwiftData 匯入共用資料庫的方式
    let importer: LegacyStoreImporter

    /// 比對兩個資料庫的方式
    let comparison: LedgerComparison

    /// 把共用資料庫記為主要來源的方式
    let recorder: PrimarySwitchRecorder

    /// 存在 SwiftData 的幣別快取
    let legacyCurrencyCache: any CurrencyCacheProtocol

    /// 切換之後使用的幣別快取
    let sharedCurrencyCache: SharedCurrencyCache

    /// 取得目前時間，用來計算切換花的時間
    let now: @Sendable () -> Date

    /// 記錄一件工作的摘要
    let recordSummary: @Sendable (MigrationSummary) -> Void
}

// MARK: - Nested Types

extension SwitchProcedure {

    /// 切換的結果
    enum Outcome: Equatable, Sendable {

        /// 已經以共用資料庫為主
        case switched

        /// 維持以 SwiftData 為主
        ///
        /// - Parameter reason: 狀態頁顯示的原因
        case aborted(MigrationAttentionReason)
    }
}

// MARK: - Internal Method

extension SwitchProcedure {

    /// 執行一次切換；沒有完成時狀態檔仍以 SwiftData 為主
    ///
    /// - Parameters:
    ///   - access: 共用資料庫的開啟與讀取結果
    ///   - extent: SwiftData 的資料截至什麼時候；已經退役又再匯入時不是現在
    ///   - canRebuild: 兩邊不同時是否可以清空匯入過的共用資料庫再匯入；它可能有只存在那裡的訂單時為 `false`
    /// - Returns: 切換的結果
    func run(
        from access: SharedLedgerAccess,
        legacyData extent: LegacyDataExtent = .upToSwitch,
        canRebuild: Bool = true
    ) async -> Outcome {
        let startTime = now()
        var recordCounts: [DatasetEntity: Int] = [:]
        var failure: SwitchFailure?
        do throws(SwitchFailure) {
            try await switchStores(
                from: access,
                legacyData: extent,
                canRebuild: canRebuild,
                counting: &recordCounts
            )
        } catch {
            failure = error
        }

        if let failure {
            await ledger.recordIssue(MigrationIssue(.primarySwitchAborted, detail: failure.code))
        }
        clearUnfinishedImports()
        recordSummary(
            .switched(
                MigrationSwitchSummary(
                    failure: failure,
                    recordCounts: recordCounts,
                    duration: now().timeIntervalSince(startTime)
                )
            )
        )
        return failure.map { .aborted($0.attentionReason) } ?? .switched
    }

    /// 複製幣別快取，切換之後離線時仍有幣別清單
    ///
    /// - Throws: 沒有複製時丟出 `.currencyCacheNotCopied`
    func copyCurrencyCache() async throws(SwitchFailure) {
        do throws(PersistenceError) {
            try await sharedCurrencyCache.copy(from: legacyCurrencyCache)
        } catch {
            AppLogger.persistence.error("幣別快取沒有複製：\(String(describing: error))")
            throw .currencyCacheNotCopied
        }
    }
}

// MARK: - Private Method

private extension SwitchProcedure {

    /// 上次切換中止時 SwiftData 的 checksum，沒有中止過時為 `nil`
    var lastMismatchedChecksum: String? {
        guard case .established(let state) = stateStore.access else {
            return nil
        }
        return state.lastMismatchedLegacyChecksum
    }

    /// 匯入、比對並改以共用資料庫為主
    ///
    /// - Parameters:
    ///   - access: 共用資料庫的開啟與讀取結果
    ///   - extent: SwiftData 的資料截至什麼時候
    ///   - canRebuild: 是否可以清空匯入過的共用資料庫再匯入
    ///   - recordCounts: 讀出的每一種紀錄的筆數
    /// - Throws: 沒有切換時丟出原因
    func switchStores(
        from access: SharedLedgerAccess,
        legacyData extent: LegacyDataExtent,
        canRebuild: Bool,
        counting recordCounts: inout [DatasetEntity: Int]
    ) async throws(SwitchFailure) {
        do throws(MigrationStateError) {
            // 連續太多次沒有結束時，之後的啟動不再自動切換
            try stateStore.recordImportStart()
        } catch {
            logStateFailure(error)
            throw .stateFileNotWritten
        }

        var hasRebuilt = false
        if isImportNeeded(for: access, canRebuild: canRebuild) {
            try await importLegacyStore()
            // 匯入過的帳本清空再匯入就是一次重建
            hasRebuilt = access.status?.importCompletedAt != nil
        }
        let result = try await matchStores(
            canRebuild: canRebuild && !hasRebuilt,
            counting: &recordCounts
        )
        try await copyCurrencyCache()

        do throws(MigrationStateError) {
            try await recorder.recordSwitch(legacyData: extent)
        } catch {
            logStateFailure(error)
            throw .stateFileNotWritten
        }
        // 已經切換；以下的紀錄寫不進去時，由下次啟動依狀態檔補寫
        await recorder.recordSwitchInLedger(checksum: result.legacyChecksum)
        preparer.setKeepsLedgerOnRebuild(false)
    }

    /// 要不要先匯入才能比對
    ///
    /// - Parameters:
    ///   - access: 共用資料庫的開啟與讀取結果
    ///   - canRebuild: 是否可以清空匯入過的共用資料庫再匯入
    /// - Returns: 沒有匯入過，或之前發現不同卻還沒重建時為 `true`；中止過時先比對，來源有改變才重建；
    ///   讀不到共用資料庫時，可以清空才匯入
    func isImportNeeded(for access: SharedLedgerAccess, canRebuild: Bool) -> Bool {
        guard let status = access.status else {
            return canRebuild
        }
        guard status.importCompletedAt != nil else {
            return true
        }
        return canRebuild && !status.isImported && lastMismatchedChecksum == nil
    }

    /// 匯入一次
    ///
    /// - Throws: 沒有開始或沒有完成時丟出 `.importNotCompleted`
    func importLegacyStore() async throws(SwitchFailure) {
        let attempt = await importer.run()
        guard attempt == .ended(.completed) else {
            throw .importNotCompleted(await attentionReason(for: attempt))
        }
        preparer.setKeepsLedgerOnRebuild(false)
    }

    /// 匯入沒有完成時狀態頁顯示的原因
    ///
    /// - Parameter attempt: 匯入的結果
    /// - Returns: 沒有開始的原因；開始之後才失敗時，看是否還會自動再試
    func attentionReason(
        for attempt: LegacyStoreImporter.Attempt
    ) async -> MigrationAttentionReason {
        if let reason = attempt.stopReason {
            return reason
        }
        let failureCount = await ledger.status()?.consecutiveImportFailures ?? 0
        return failureCount >= MigrationMode.maximumConsecutiveFailures
            ? .repeatedFailures
            : .switchAborted
    }

    /// 確認兩邊相同；資料不同時重建一次再比對
    ///
    /// - Parameters:
    ///   - canRebuild: 是否可以重建，而且這次切換還沒重建過
    ///   - recordCounts: 讀出的每一種紀錄的筆數
    /// - Returns: 兩邊相同的那次比對
    /// - Throws: 讀取或記錄失敗，或仍然不同時丟出原因
    func matchStores(
        canRebuild: Bool,
        counting recordCounts: inout [DatasetEntity: Int]
    ) async throws(SwitchFailure) -> LedgerComparisonResult {
        var result = try await compareStores(counting: &recordCounts)
        if canRebuild, result.outcome == .mismatched {
            // 來源和上次中止時相同，重建只會得到同樣的結果
            guard result.legacyChecksum != lastMismatchedChecksum else {
                throw .notEqual
            }
            try await importLegacyStore()
            result = try await compareStores(counting: &recordCounts)
        }
        switch result.outcome {
        case .matched:
            return result

        case .resultMismatched:
            throw .resultsNotEqual

        case .mismatched:
            recordMismatch(legacyChecksum: result.legacyChecksum)
            throw .notEqual

        case .legacyStoreEmpty:
            throw .legacyStoreEmpty
        }
    }

    /// 讀過每張照片的內容，比對兩個資料庫一次並記下結果
    ///
    /// - Parameter recordCounts: 讀出的每一種紀錄的筆數
    /// - Returns: 比對的結果
    /// - Throws: 讀不出 SwiftData 或記不下結果時丟出原因
    func compareStores(
        counting recordCounts: inout [DatasetEntity: Int]
    ) async throws(SwitchFailure) -> LedgerComparisonResult {
        let result: LedgerComparisonResult
        do throws(PersistenceError) {
            let baseline = try await comparison.takeSnapshot()
            recordCounts = baseline.ledger.recordCounts
            result = try await comparison.compare(baseline)
        } catch {
            AppLogger.persistence.error("切換時讀不出 SwiftData：\(String(describing: error))")
            throw .legacyStoreUnreadable
        }

        guard await ledger.recordComparison(result) else {
            throw .comparisonNotRecorded
        }
        return result
    }

    /// 記下中止當時的來源，寫不進去時下次啟動會再重建一次
    ///
    /// - Parameter legacyChecksum: SwiftData 的 checksum
    func recordMismatch(legacyChecksum: String?) {
        do throws(MigrationStateError) {
            try stateStore.recordMismatch(legacyChecksum: legacyChecksum)
        } catch {
            logStateFailure(error)
        }
    }

    /// 切換結束，清除沒有結束的次數；清不掉時只會少一次自動嘗試的機會
    func clearUnfinishedImports() {
        do throws(MigrationStateError) {
            try stateStore.clearUnfinishedImports()
        } catch {
            logStateFailure(error)
        }
    }

    /// 記下狀態檔沒有寫入的原因
    ///
    /// - Parameter error: 狀態檔的錯誤
    func logStateFailure(_ error: MigrationStateError) {
        AppLogger.persistence.error("遷移狀態沒有更新：\(String(describing: error))")
    }
}
