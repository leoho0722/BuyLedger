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

    /// 放被移開的帳本的目錄，每一份是一個以時間命名的子目錄
    let movedAsideDirectory: URL

    /// 目前的時間，用在子目錄的名稱
    let now: Now

    /// 記下帳本不能使用的原因與錯誤的型別，內容不含路徑、錯誤的訊息與帳本的內容
    let reportFailure: ReportFailure
}

// MARK: - Nested Types

extension LedgerLaunchProcedure {

    /// 目前的時間
    typealias Now = @Sendable () -> Date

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

    /// 接著做完上次中斷的移開，或開啟帳本；連續多次在途中結束時不開啟
    ///
    /// - Returns: 帳本可以使用，或不能使用的原因
    /// - Throws: 被取消時丟出 `CancellationError`
    func start() async throws -> LedgerLaunchResult {
        if let move = findUnfinishedMove() {
            // 使用者已經決定移開，做完之前不再開啟原本的帳本，也不受中斷次數影響
            return try await finishMove(move)
        }

        let limit = Int(SharedData.LaunchFailureReason.Companion.shared.MAX_INTERRUPTIONS)
        // 沒有帳本時不擋，否則會要求移開不存在的帳本
        guard recordStore.record.interruptionCount < limit || !ledger.object.hasDatabaseFile() else {
            return makeUnusable(.OPENING_INTERRUPTED)
        }
        return try await openLedger()
    }

    /// 執行使用者選的處置
    ///
    /// - Parameters:
    ///   - resolution: 使用者選的處置
    ///   - problem: 使用者做選擇時的原因
    /// - Returns: 帳本可以使用，或不能使用的原因
    /// - Throws: 被取消時丟出 `CancellationError`
    func resolve(
        _ resolution: SharedData.LaunchResolution,
        for problem: LedgerLaunchResult.LedgerProblem
    ) async throws -> LedgerLaunchResult {
        switch resolution {
        case .RETRY:
            try await retry(problem)

        case .MOVE_ASIDE:
            try await moveAside(problem)

        case .START_EMPTY:
            try await startEmpty(problem)
        }
    }
}

// MARK: - Private Method

private extension LedgerLaunchProcedure {

    /// 再試一次：帳本已經移開時接著建立新的，否則開啟原本的帳本
    ///
    /// - Parameter problem: 使用者做選擇時的原因
    /// - Returns: 帳本可以使用，或不能使用的原因；原因和之前相同時標記為沒有做完
    /// - Throws: 被取消時丟出 `CancellationError`
    func retry(_ problem: LedgerLaunchResult.LedgerProblem) async throws -> LedgerLaunchResult {
        let result: LedgerLaunchResult
        if let move = findUnfinishedMove() {
            if isMoved(move) {
                result = try await finishMove(move)
            } else if cancelMove() {
                // 之前選的移開還沒有開始，使用者改成再試一次
                result = try await openLedger()
            } else {
                result = .unusable(problem)
            }
        } else {
            result = try await openLedger()
        }
        guard case .unusable(let newProblem) = result, newProblem.reason == problem.reason else {
            return result
        }

        return makeUnfinished(newProblem)
    }

    /// 帳本不見時，記下使用者同意從空白帳本開始，再建立它
    ///
    /// 不記移開的目標：沒有帳本可以移開，而且紀錄清不掉時，下次啟動會移走新的帳本
    ///
    /// - Parameter problem: 使用者做選擇時的原因，記不下來時再回報一次
    /// - Returns: 帳本可以使用，或沒有做完
    /// - Throws: 被取消時丟出 `CancellationError`
    func startEmpty(_ problem: LedgerLaunchResult.LedgerProblem) async throws -> LedgerLaunchResult {
        let isStored = recordStore.update {
            $0.hasConfirmedEmptyLedger = true
            $0.legacyFiles = .kept
        }
        guard isStored else {
            return makeUnfinished(problem)
        }
        return try await openLedger()
    }

    /// 記下目標、原因與使用者的同意，再移開帳本；上一次沒有做完時沿用同一個目標
    ///
    /// - Parameter problem: 使用者做選擇時的原因，記不下來時再回報一次
    /// - Returns: 帳本可以使用，或沒有做完
    /// - Throws: 被取消時丟出 `CancellationError`
    func moveAside(_ problem: LedgerLaunchResult.LedgerProblem) async throws -> LedgerLaunchResult {
        let move = findUnfinishedMove() ?? LaunchRecord.UnfinishedMove(
            directoryName: makeDirectoryName(),
            reasonName: problem.reason.description
        )
        let isStored = recordStore.update {
            $0.unfinishedMove = move
            $0.hasConfirmedEmptyLedger = true
            $0.legacyFiles = .kept
        }
        guard isStored else {
            return makeUnfinished(problem)
        }
        return try await finishMove(move)
    }

    /// 移開帳本並建立空的帳本，做完才清除紀錄；每次都可以重做
    ///
    /// - Parameter move: 目標與移開之前的原因
    /// - Returns: 帳本可以使用，或沒有做完
    /// - Throws: 被取消時丟出 `CancellationError`
    func finishMove(_ move: LaunchRecord.UnfinishedMove) async throws -> LedgerLaunchResult {
        let target = directory(of: move).path(percentEncoded: false)
        switch try await ledger.object.moveAside(targetDirectory: target) {
        case .MOVED:
            clearFinishedMove()
            return try await openLedger()

        case .DIRECTORY_NOT_MOVED:
            return makeUnusable(
                SharedData.LaunchFailureReason(move.reasonName) ?? .UNREADABLE,
                hasFailedResolution: true,
                hasUnfinishedMove: true
            )

        case .DATABASE_NOT_CREATED:
            return makeUnusable(.NOT_CREATED, hasFailedResolution: true)
        }
    }

    /// 尋找還沒做完的移開；其實已經做完，只是紀錄沒有清掉時，再清除一次
    ///
    /// - Returns: 還沒做完的移開；沒有紀錄或已經做完時為 `nil`
    func findUnfinishedMove() -> LaunchRecord.UnfinishedMove? {
        guard let move = recordStore.record.unfinishedMove else {
            return nil
        }
        guard isMoved(move), ledger.object.hasDatabaseFile() else {
            return move
        }

        clearFinishedMove()
        return nil
    }

    /// 在同一次寫入清除做完的移開並把中斷次數歸零，否則新的帳本會被當成一直中斷的那一份
    ///
    /// 清不掉也不影響開啟：目標與新的帳本都在，之後每次啟動都看得出已經做完
    func clearFinishedMove() {
        _ = recordStore.update {
            $0.unfinishedMove = nil
            $0.interruptionCount = 0
        }
    }

    /// 取消還沒開始的移開，同時撤回使用者對空白帳本的同意；之後帳本不見時仍是遺失
    ///
    /// - Returns: 紀錄確定已經清除時為 `true`；不是的時候不可以開啟帳本，否則下次啟動會移走它
    func cancelMove() -> Bool {
        recordStore.update {
            $0.unfinishedMove = nil
            $0.hasConfirmedEmptyLedger = false
            $0.hasOpenedLedger = true
        }
    }

    /// 帳本是不是已經離開原本的位置
    ///
    /// - Parameter move: 記下的移開
    /// - Returns: 目標目錄存在時為 `true`
    func isMoved(_ move: LaunchRecord.UnfinishedMove) -> Bool {
        FileManager.default.fileExists(atPath: directory(of: move).path(percentEncoded: false))
    }

    /// 移開後的目錄
    ///
    /// - Parameter move: 記下的移開
    /// - Returns: 目錄的位置
    func directory(of move: LaunchRecord.UnfinishedMove) -> URL {
        movedAsideDirectory.appending(path: move.directoryName, directoryHint: .notDirectory)
    }

    /// 以目前的時間為移開的帳本命名
    ///
    /// - Returns: UTC 時間，字母順序就是先後；已經有同名的目錄時加上編號
    func makeDirectoryName() -> String {
        let timestamp = now().formatted(.compactUTCTimestamp)
        var name = timestamp
        var number = 1
        while FileManager.default.fileExists(
            atPath: movedAsideDirectory.appending(path: name).path(percentEncoded: false)
        ) {
            number += 1
            name = "\(timestamp)-\(number)"
        }
        return name
    }

    /// 記下這次開啟，再開啟並檢查帳本；有結果之後才歸零，所以升級、檢查與清理照片的途中結束都算中斷
    ///
    /// - Returns: 帳本可以使用，或不能使用的原因
    /// - Throws: 被取消時丟出 `CancellationError`
    func openLedger() async throws -> LedgerLaunchResult {
        // 沒有帳本可以開啟時不算；寫不進去時照常開啟
        if ledger.object.hasDatabaseFile() {
            _ = recordStore.update { $0.interruptionCount += 1 }
        }
        let result = try await openAndCleanUp()
        // 可以使用時已經一起歸零，這時內容相同，不會再寫一次
        _ = recordStore.update { $0.interruptionCount = 0 }
        return result
    }

    /// 開啟並檢查既有的帳本，通過後清理照片；第一次使用，或使用者同意從空白開始時建立
    ///
    /// - Returns: 帳本可以使用，或不能使用的原因；不能使用時不建立也不修改任何檔案
    /// - Throws: 被取消時丟出 `CancellationError`
    func openAndCleanUp() async throws -> LedgerLaunchResult {
        switch try await ledger.object.openAndCheck().sealedType() {
        case .usable:
            try await ledger.object.cleanUpPhotos()
            return try await confirmLedger()

        case .missing:
            guard isLedgerLost else {
                return try await createLedger()
            }

            keepLegacyFiles()
            return makeUnusable(.MISSING)

        case .failed(let failure):
            let reason = failure.value.reason
            if reason == .DAMAGED, !ledger.object.hasDatabaseFile() {
                // 只剩照片，帳本的內容已經不見了
                keepLegacyFiles()
            }
            return makeUnusable(reason, errorType: failure.value.errorType)
        }
    }

    /// 有舊版 App 留下的檔案時，依帳本的內容決定保留或可以刪除，再回報可以使用
    ///
    /// 帳本沒有訂單時，舊檔案可能是唯一的資料；保留的標記寫不進去就先不開放使用，否則新增訂單後會被刪除
    ///
    /// - Returns: 帳本可以使用，或標記寫不進去
    /// - Throws: 被取消時丟出 `CancellationError`
    func confirmLedger() async throws -> LedgerLaunchResult {
        guard legacyFiles.mayExist else {
            return makeUsable()
        }

        let previous = recordStore.record.legacyFiles
        switch try await ledger.object.checkContents() {
        case .NO_ORDERS:
            guard markUsable(legacyFiles: .kept) else {
                return makeUnusable(.RECORD_NOT_WRITTEN)
            }
            return .usable(canDeleteLegacyFiles: false)

        case .COMPLETE where previous != .kept:
            _ = markUsable(legacyFiles: .confirmedOnce)
            return .usable(canDeleteLegacyFiles: previous == .confirmedOnce)

        case .COMPLETE, .PHOTOS_MISSING, .UNKNOWN:
            return makeUsable()
        }
    }

    /// 有舊版 App 留下的檔案時標記保留；寫不進去時下次啟動會再判斷一次
    func keepLegacyFiles() {
        guard legacyFiles.mayExist else {
            return
        }

        _ = recordStore.update { $0.legacyFiles = .kept }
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

    /// 記下開啟過帳本，再回報可以使用；寫不進去時照常使用，舊版 App 留下的檔案這次不刪除
    ///
    /// - Returns: 帳本可以使用
    func makeUsable() -> LedgerLaunchResult {
        _ = markUsable()
        return .usable(canDeleteLegacyFiles: false)
    }

    /// 在同一次寫入記下開啟過帳本、撤回使用者的同意，並把中斷次數歸零
    ///
    /// - Parameter legacyFiles: 舊版 App 留下的檔案可不可以刪除；不改變時為 `nil`
    /// - Returns: 確定已經存下時為 `true`
    func markUsable(legacyFiles: LaunchRecord.LegacyFileStatus? = nil) -> Bool {
        recordStore.update {
            $0.hasOpenedLedger = true
            $0.hasConfirmedEmptyLedger = false
            $0.unfinishedMove = nil
            $0.interruptionCount = 0
            $0.legacyFiles = legacyFiles ?? $0.legacyFiles
        }
    }

    /// 使用者選的處置沒有開始，維持原本的原因
    ///
    /// - Parameter problem: 使用者做選擇時的原因
    /// - Returns: 標記為沒有做完的結果
    func makeUnfinished(_ problem: LedgerLaunchResult.LedgerProblem) -> LedgerLaunchResult {
        var problem = problem
        problem.hasFailedResolution = true
        return .unusable(problem)
    }

    /// 帳本不能使用，同時記下原因與錯誤的型別
    ///
    /// - Parameters:
    ///   - reason: 不能使用的原因
    ///   - hasFailedResolution: 上一次選的處置是否沒有做完
    ///   - hasUnfinishedMove: 使用者是否已經確認移開，但帳本還在原本的位置
    ///   - errorType: 造成失敗的錯誤的型別名稱；沒有時為 `nil`
    /// - Returns: 帳本不能使用的結果
    func makeUnusable(
        _ reason: SharedData.LaunchFailureReason,
        hasFailedResolution: Bool = false,
        hasUnfinishedMove: Bool = false,
        errorType: String? = nil
    ) -> LedgerLaunchResult {
        let cause = [reason.description, errorType].compactMap(\.self).joined(separator: "，")
        reportFailure("帳本不能使用：\(cause)")
        var problem = LedgerLaunchResult.LedgerProblem(reason: reason)
        problem.hasFailedResolution = hasFailedResolution
        problem.hasUnfinishedMove = hasUnfinishedMove
        return .unusable(problem)
    }
}
