//
//  MigrationLaunchPreparer.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import KotlinRuntime
import Synchronization

/// 以遷移引擎提供共用程式碼的啟動準備，並執行使用者在阻擋畫面選的動作
final class MigrationLaunchPreparer: KotlinBase, SharedCapabilities.AppLaunchPreparer {

    // MARK: - Properties

    /// 資料遷移的操作
    private let migrationService: MigrationService

    /// 把打不開的 SwiftData 檔案移到備份目錄
    private let quarantineStore: QuarantineStore

    /// 是否要開始準備；第一個畫面就確定不能繼續時不開始，不碰任何一個資料庫
    private let needsPreparation: Bool

    /// 由鎖保護的進度與接收端
    private let lockedState: Mutex<State>

    // MARK: - Init

    /// 指定遷移操作與復原 SwiftData 的方式，建立時不開始準備
    ///
    /// - Parameters:
    ///   - migrationService: 資料遷移的操作
    ///   - initialGate: 第一個畫面使用的關卡
    ///   - quarantineStore: 把打不開的 SwiftData 檔案移到備份目錄
    init(
        migrationService: MigrationService,
        initialGate: MigrationStatus.LaunchGate,
        quarantineStore: @escaping QuarantineStore
    ) {
        self.migrationService = migrationService
        self.quarantineStore = quarantineStore
        switch initialGate {
        case .checking, .preparing, .ready:
            needsPreparation = true

        case .blocked, .legacyStoreUnavailable:
            needsPreparation = false
        }
        lockedState = Mutex(State(progress: LaunchProgress(gate: initialGate)))
        super.init()
    }

    // MARK: - Internal Method

    /// 目前的結果，第一個畫面與處置做完時使用；看狀態檔就能確定不能繼續時，一開始就是阻擋
    ///
    /// - Returns: 目前知道的結果
    func currentReadiness() -> any SharedCapabilities.LaunchReadiness {
        lockedState.withLock { $0.progress.outcome }.sharedReadiness
    }

    /// 開始準備並送出每次改變的結果，直到被取消
    ///
    /// - Parameter emitter: 接收結果的物件
    /// - Throws: 呼叫端被取消時丟出 `CancellationError`
    func observe(emitter: any SharedCapabilities.LaunchReadinessEmitter) async throws {
        let receiver = KotlinReference(emitter)
        lockedState.withLock { $0.attach(receiver) }
        defer {
            lockedState.withLock { $0.detach() }
        }

        if needsPreparation, await prepareUntilReady() {
            await followImport()
        } else {
            // 剩下復原 SwiftData，結果由 `resolve` 送出，所以接收端要留到被取消
            let untilCancelled = AsyncStream<Never> { _ in }
            for await _ in untilCancelled {}
        }
        try Task.checkCancellation()
    }

    /// 執行使用者選的事，做完才返回；目前的原因和說明的不同時不執行
    ///
    /// - Parameters:
    ///   - resolutionCode: `LaunchSelection` 的代碼
    ///   - explanation: 使用者做選擇時的 `LaunchExplanation` 文字
    /// - Throws: 讀不懂代碼或說明時丟出 `ResolutionError.unreadable`
    func resolve(resolutionCode: String, explanation: String) async throws {
        guard let selection = LaunchSelection(code: resolutionCode),
              let explanation = LaunchExplanation(text: explanation) else {
            throw ResolutionError.unreadable
        }

        switch selection {
        case .recoveryCancellation:
            update { $0.cancelRecovery() }

        case .resolution(.recoverLegacyStore):
            await recoverLegacyStore(for: explanation)

        case .resolution(let resolution):
            guard let reason = explanation.block?.reason else {
                throw ResolutionError.unreadable
            }
            migrationService.send(.resolveBlock(resolution, reason: reason))
            // 結果由 `prepare` 的關卡送出；等引擎做完，畫面在這之前不能再選一次
            await migrationService.waitUntilIdle()
        }
    }
}

// MARK: - Nested Types

extension MigrationLaunchPreparer {

    /// 把打不開的 SwiftData 檔案移到備份目錄
    ///
    /// - Throws: 沒有搬完時丟出 `PersistenceRecoveryError`
    typealias QuarantineStore = @Sendable () async throws(PersistenceRecoveryError) -> Void

    /// 不能執行使用者選的事
    enum ResolutionError: Error {

        /// 讀不懂處置代碼或說明
        case unreadable
    }
}

private extension MigrationLaunchPreparer {

    /// 接收結果的 Kotlin 物件，可以從任何執行緒使用
    typealias Receiver = KotlinReference<any SharedCapabilities.LaunchReadinessEmitter>

    /// 由鎖保護的進度與接收端
    ///
    /// 在鎖裡送出結果，順序才會和進度一致，`observe(emitter:)` 返回之後也不會再送出；接收端只把結果放進佇列，不會等待
    struct State: Sendable {

        /// 啟動準備的進度
        var progress: LaunchProgress

        /// 上一次送出的結果，還沒送出過時為 `nil`
        private var sentOutcome: LaunchOutcome?

        /// 接收結果的物件，沒有在觀察時為 `nil`
        private var receiver: Receiver?

        /// 建立還沒有接收端的狀態
        ///
        /// - Parameter progress: 一開始的進度
        init(progress: LaunchProgress) {
            self.progress = progress
        }

        /// 換成新的接收端，先送出目前的結果
        ///
        /// - Parameter receiver: 接收結果的物件
        mutating func attach(_ receiver: Receiver) {
            self.receiver = receiver
            sentOutcome = nil
            sendIfChanged()
        }

        /// 不再送出結果
        mutating func detach() {
            receiver = nil
        }

        /// 結果和上一次不同時送出；相同時不送，否則畫面會以為處置已經做完
        mutating func sendIfChanged() {
            let outcome = progress.outcome
            guard let receiver, outcome != sentOutcome else {
                return
            }

            sentOutcome = outcome
            receiver.object.emit(readiness: outcome.sharedReadiness)
        }
    }
}

// MARK: - Private Method

private extension MigrationLaunchPreparer {

    /// 改變進度，結果不同時送出
    ///
    /// - Parameter change: 要做的改變
    func update(_ change: (inout LaunchProgress) -> Void) {
        lockedState.withLock { state in
            change(&state.progress)
            state.sendIfChanged()
        }
    }

    /// 要求準備一次，持續更新關卡，直到主內容可以出現或不再改變
    ///
    /// - Returns: 主內容可以出現時為 `true`；只剩復原 SwiftData 或已經取消時為 `false`
    func prepareUntilReady() async -> Bool {
        for await gate in migrationService.prepare() {
            guard gate != .ready else {
                return true
            }
            update { $0.gate = gate }
        }
        return false
    }

    /// 主內容可以出現之後，持續回報 SwiftData 的資料匯入了沒有
    func followImport() async {
        for await status in migrationService.statuses() {
            update {
                $0.gate = .ready
                $0.isLegacyDataImported = status.mode.hasImportedLegacyData
            }
        }
    }

    /// 把 SwiftData 的檔案移到備份目錄；失敗時保留原因，可以再試
    ///
    /// - Parameter explanation: 使用者確認時畫面顯示的說明
    func recoverLegacyStore(for explanation: LaunchExplanation) async {
        let canBegin = lockedState.withLock { $0.progress.beginRecovery(for: explanation) }
        guard canBegin else {
            return
        }

        do throws(PersistenceRecoveryError) {
            try await quarantineStore()
            update { $0.finishRecovery(failureReason: nil) }
        } catch {
            let failureReason = error.localizedDescription
            update { $0.finishRecovery(failureReason: failureReason) }
        }
    }
}

private extension MigrationMode {

    /// SwiftData 的資料是否已經匯入共用資料庫；不能確定時視為還沒有
    var hasImportedLegacyData: Bool {
        switch self {
        case .imported, .comparing, .sharedPrimary,
             .needsAttention(.sharedStoreIsPrimary), .needsAttention(.alignmentFailed),
             .needsAttention(.writeBackUnavailable), .needsAttention(.photosMissing):
            true

        case .notImported, .importing, .needsAttention:
            false
        }
    }
}
