//
//  MigrationLaunchPreparerTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `MigrationLaunchPreparer` 的單元測試，以替身引擎驗證送出的結果、交給引擎的工作與復原 SwiftData
///
/// - Note: 等待的結果一直沒有送出時不會停止等待，以時間上限讓測試失敗
@Suite(.timeLimit(.hangLimit))
struct MigrationLaunchPreparerTests {

    /// 驗證第一個畫面依建立時的關卡決定，這時還沒開始準備
    ///
    /// - Parameter example: 關卡與預期的結果
    @Test("第一個畫面依建立時的關卡決定", arguments: GateExample.allCases)
    func currentReadiness_各種關卡_對應第一個畫面(example: GateExample) {
        // Given
        let engine = FakeMigrationService()
        let preparer = makePreparer(engine, gate: example.gate)

        // When
        let readiness = preparer.object.currentReadiness()

        // Then
        #expect(RecordingLaunchReadinessEmitter.Record(readiness) == example.record)
        #expect(engine.preparationCount == 0)
        #expect(engine.requests.isEmpty)
    }

    /// 驗證準備完成之前都不能顯示主內容，之後回報資料可用，SwiftData 的狀況改變時再更新；只要求準備一次
    @Test("準備完成才回報資料可用，SwiftData 的狀況改變時更新")
    func observe_準備到資料可用_依序送出結果() async {
        // Given
        let engine = FakeMigrationService()
        let preparer = makePreparer(engine, gate: .checking)
        let emitter = KotlinReference(RecordingLaunchReadinessEmitter())
        var arrivals = emitter.object.arrivals.makeAsyncIterator()
        let observation = observe(preparer, emitter)
        var received = [await arrivals.next()]

        // When
        engine.update(gate: .preparing)
        received.append(await arrivals.next())
        engine.update(gate: .ready, legacyData: .pendingImport)
        received.append(await arrivals.next())
        engine.update(gate: .ready, mode: .sharedPrimary)
        engine.update(gate: .ready, legacyData: .imported)
        received.append(await arrivals.next())
        observation.cancel()
        _ = await observation.result

        // Then
        #expect(
            received == [
                .preparing(isUpdatingData: false),
                .preparing(isUpdatingData: true),
                .dataAvailable(legacyData: .pendingImport),
                .dataAvailable(legacyData: .imported),
            ]
        )
        #expect(emitter.object.records.count == 4)
        #expect(engine.preparationCount == 1)
        #expect(engine.requests.isEmpty)
    }

    /// 驗證主內容可以出現時，照引擎的狀態回報 SwiftData 的資料有沒有匯入
    ///
    /// - Parameter legacyData: 引擎回報的狀況
    @Test(
        "照引擎的狀態回報舊資料有沒有匯入",
        arguments: [.pendingImport, .imported, .absent] as [LegacyDataState]
    )
    func observe_主內容可以出現_回報舊資料的狀況(legacyData: LegacyDataState) async {
        // Given
        let engine = FakeMigrationService(
            status: MigrationStatus(gate: .ready, mode: .sharedPrimary, legacyData: legacyData)
        )
        let preparer = makePreparer(engine, gate: .checking)
        let emitter = KotlinReference(RecordingLaunchReadinessEmitter())
        var arrivals = emitter.object.arrivals.makeAsyncIterator()

        // When
        let observation = observe(preparer, emitter)
        let first = await arrivals.next()
        let second = await arrivals.next()
        observation.cancel()
        _ = await observation.result

        // Then
        #expect(first == .preparing(isUpdatingData: false))
        #expect(second == .dataAvailable(legacyData: legacyData))
    }

    // spectra-scenario: primary-store-switch / The shared database file is missing
    // spectra-scenario: primary-store-switch / The app lock comes first
    /// 驗證阻擋時交出可以選的事、要不要確認與解鎖、狀態頁的入口，以及鎖定時要不要先隱藏內容
    ///
    /// - Parameter example: 阻擋畫面的內容與預期的選項
    @Test("阻擋時交出選項、確認與解鎖條件", arguments: BlockExample.allCases)
    func observe_阻擋_交出選項與條件(example: BlockExample) async throws {
        // Given
        let engine = FakeMigrationService()
        let preparer = makePreparer(engine, gate: .checking)
        let emitter = KotlinReference(RecordingLaunchReadinessEmitter())
        var arrivals = emitter.object.arrivals.makeAsyncIterator()
        let observation = observe(preparer, emitter)
        _ = await arrivals.next()

        // When
        engine.update(gate: .blocked(example.block))
        let record = await arrivals.next()
        observation.cancel()
        _ = await observation.result

        // Then
        let prompt = try #require(record?.prompt)
        #expect(prompt.options == example.options)
        #expect(prompt.hasFailedResolution == example.block.hasFailedResolution)
        #expect(prompt.offersMigrationStatus == example.offersMigrationStatus)
        #expect(prompt.hidesContentWhileLocked == example.hidesContentWhileLocked)
        #expect(
            LaunchExplanation(text: prompt.explanation) == LaunchExplanation(block: example.block)
        )
    }

    /// 驗證使用者重試後仍然阻擋時，先回報更新中，再換成新的原因
    ///
    /// - Throws: 收到的結果不是處置畫面時丟出錯誤
    @Test("重試後仍然阻擋時換成新的原因")
    func observe_重試後仍然阻擋_換成新的原因() async throws {
        // Given
        let missing = LaunchBlock(reason: .sharedUnavailable(.fileMissing))
        let damaged = LaunchBlock(reason: .sharedUnavailable(.damaged), sharedOrderCount: 3)
        let engine = FakeMigrationService(status: MigrationStatus(gate: .blocked(missing)))
        let preparer = makePreparer(engine, gate: .checking)
        let emitter = KotlinReference(RecordingLaunchReadinessEmitter())
        var arrivals = emitter.object.arrivals.makeAsyncIterator()
        let observation = observe(preparer, emitter)
        _ = await arrivals.next()
        let first = await arrivals.next()

        // When
        engine.update(gate: .preparing)
        let second = await arrivals.next()
        engine.update(gate: .blocked(damaged))
        let third = await arrivals.next()
        observation.cancel()
        _ = await observation.result

        // Then
        let firstPrompt = try #require(first?.prompt)
        let thirdPrompt = try #require(third?.prompt)
        #expect(LaunchExplanation(text: firstPrompt.explanation)?.block == missing)
        #expect(second == .preparing(isUpdatingData: true))
        #expect(LaunchExplanation(text: thirdPrompt.explanation)?.block == damaged)
        #expect(emitter.object.records.count == 4)
    }

    /// 驗證第一個畫面就確定不能繼續時不開始準備，兩個資料庫都不會被開啟或改變
    ///
    /// - Parameter gate: 第一個畫面使用的關卡
    @Test(
        "第一個畫面就阻擋時不開始準備",
        arguments: [
            .blocked(LaunchBlock(reason: .newerState)),
            .legacyStoreUnavailable,
        ] as [MigrationStatus.LaunchGate]
    )
    func observe_第一個畫面就阻擋_不開始準備(gate: MigrationStatus.LaunchGate) async {
        // Given
        let engine = FakeMigrationService(status: MigrationStatus(gate: gate))
        let preparer = makePreparer(engine, gate: gate)
        let emitter = KotlinReference(RecordingLaunchReadinessEmitter())
        var arrivals = emitter.object.arrivals.makeAsyncIterator()

        // When
        let observation = observe(preparer, emitter)
        let first = await arrivals.next()
        observation.cancel()
        _ = await observation.result

        // Then
        #expect(first?.prompt != nil)
        #expect(emitter.object.records.count == 1)
        #expect(engine.preparationCount == 0)
        #expect(engine.requests.isEmpty)
    }

    /// 驗證被取消時丟出取消錯誤，之後的改變只記下來，不再送給接收端
    @Test("取消後丟出取消錯誤，不再送出結果")
    func observe_取消_丟出取消錯誤且不再送出() async throws {
        // Given
        let engine = FakeMigrationService(status: MigrationStatus(gate: .legacyStoreUnavailable))
        let preparer = makePreparer(engine, gate: .legacyStoreUnavailable)
        let emitter = KotlinReference(RecordingLaunchReadinessEmitter())
        var arrivals = emitter.object.arrivals.makeAsyncIterator()
        let observation = observe(preparer, emitter)
        _ = await arrivals.next()

        // When
        observation.cancel()

        // Then
        await #expect(throws: CancellationError.self) { try await observation.value }
        try await preparer.object.resolve(
            resolutionCode: "recoverLegacyStore",
            explanation: LaunchExplanation(block: nil).text
        )
        #expect(emitter.object.records.count == 1)
        #expect(
            RecordingLaunchReadinessEmitter.Record(preparer.object.currentReadiness())
                == .relaunchRequired
        )
    }

    /// 驗證交給引擎的動作帶著使用者做選擇時的原因，等引擎做完才返回，也不搬移 SwiftData 的檔案
    ///
    /// - Parameter resolution: 使用者選擇的動作
    /// - Throws: 執行失敗時丟出錯誤
    @Test(
        "動作帶著當時的原因交給引擎，做完才返回",
        arguments: LaunchResolution.allCases.filter { $0 != .recoverLegacyStore }
    )
    func resolve_交給引擎的動作_帶著原因並等到做完(resolution: LaunchResolution) async throws {
        // Given
        let log = EventLog()
        let engine = FakeMigrationService(waitUntilIdle: { log.append("引擎做完") })
        let block = LaunchBlock(reason: .sharedUnavailable(.fileMissing), sharedOrderCount: 3)
        let preparer = makePreparer(engine, gate: .blocked(block)) { log.append("搬移檔案") }

        // When
        try await preparer.object.resolve(
            resolutionCode: resolution.rawValue,
            explanation: LaunchExplanation(block: block).text
        )
        log.append("返回")

        // Then
        #expect(
            engine.requests == [
                .resolveBlock(resolution, reason: .sharedUnavailable(.fileMissing)),
            ]
        )
        #expect(log.events == ["引擎做完", "返回"])
    }

    /// 驗證復原 SwiftData 只搬移一次檔案，完成後要求重新啟動，不交給遷移引擎
    ///
    /// - Throws: 執行失敗時丟出錯誤
    @Test("復原 SwiftData 只搬移一次，完成後要求重新啟動")
    func resolve_復原SwiftData_搬移一次後要求重新啟動() async throws {
        // Given
        let log = EventLog()
        let engine = FakeMigrationService(status: MigrationStatus(gate: .legacyStoreUnavailable))
        let preparer = makePreparer(engine, gate: .legacyStoreUnavailable) {
            log.append("搬移檔案")
        }
        let emitter = KotlinReference(RecordingLaunchReadinessEmitter())
        var arrivals = emitter.object.arrivals.makeAsyncIterator()
        let observation = observe(preparer, emitter)
        _ = await arrivals.next()
        let explanation = LaunchExplanation(block: nil).text

        // When
        try await preparer.object.resolve(
            resolutionCode: "recoverLegacyStore",
            explanation: explanation
        )
        let record = await arrivals.next()
        try await preparer.object.resolve(
            resolutionCode: "recoverLegacyStore",
            explanation: explanation
        )
        observation.cancel()
        _ = await observation.result

        // Then
        #expect(record == .relaunchRequired)
        #expect(emitter.object.records.count == 2)
        #expect(log.events == ["搬移檔案"])
        #expect(engine.requests.isEmpty)
    }

    // spectra-scenario: persistence-error-contract / The failure screen still shows a readable reason
    /// 驗證搬移失敗時說明帶著底層錯誤的訊息，仍然可以再試一次
    ///
    /// - Parameter example: 搬移失敗的原因與預期顯示的訊息
    /// - Throws: 執行失敗，或收到的結果不是處置畫面時丟出錯誤
    @Test("搬移失敗時說明原因，可以再試一次", arguments: QuarantineFailure.allCases)
    func resolve_搬移失敗_說明原因並可以再試(example: QuarantineFailure) async throws {
        // Given
        let attempts = LockedValue(0)
        let engine = FakeMigrationService(status: MigrationStatus(gate: .legacyStoreUnavailable))
        let quarantineStore: MigrationLaunchPreparer.QuarantineStore = {
            () throws(PersistenceRecoveryError) in
            let attempt = attempts.withValue { count in
                count += 1
                return count
            }
            guard attempt > 1 else {
                throw example.error
            }
        }
        let preparer = makePreparer(
            engine,
            gate: .legacyStoreUnavailable,
            quarantineStore: quarantineStore
        )
        let emitter = KotlinReference(RecordingLaunchReadinessEmitter())
        var arrivals = emitter.object.arrivals.makeAsyncIterator()
        let observation = observe(preparer, emitter)
        _ = await arrivals.next()

        // When
        try await preparer.object.resolve(
            resolutionCode: "recoverLegacyStore",
            explanation: LaunchExplanation(block: nil).text
        )
        let failure = await arrivals.next()
        let prompt = try #require(failure?.prompt)
        try await preparer.object.resolve(
            resolutionCode: "recoverLegacyStore",
            explanation: prompt.explanation
        )
        let retried = await arrivals.next()
        observation.cancel()
        _ = await observation.result

        // Then
        #expect(prompt.hasFailedResolution)
        #expect(prompt.options == [Option(code: "recoverLegacyStore", needsConfirmation: true)])
        #expect(
            LaunchExplanation(text: prompt.explanation)
                == LaunchExplanation(block: nil, recoveryFailureReason: example.expectedReason)
        )
        #expect(retried == .relaunchRequired)
        #expect(attempts.value == 2)
    }

    /// 驗證從阻擋畫面復原失敗後可以選的動作不變，改選其他動作時不再說明復原失敗的原因
    ///
    /// - Throws: 執行失敗，或收到的結果不是處置畫面時丟出錯誤
    @Test("從阻擋畫面復原失敗後改選其他動作，不再說明失敗的原因")
    func resolve_復原失敗後改選其他動作_不再說明失敗的原因() async throws {
        // Given
        let block = LaunchBlock(
            reason: .switchAborted(.legacyStoreUnavailable),
            legacyStore: .pending(orderCount: nil)
        )
        let engine = FakeMigrationService(status: MigrationStatus(gate: .blocked(block)))
        let failingStore: MigrationLaunchPreparer.QuarantineStore = {
            () throws(PersistenceRecoveryError) in
            throw QuarantineFailure.directoryCreation.error
        }
        let preparer = makePreparer(
            engine,
            gate: .checking,
            quarantineStore: failingStore
        )
        let emitter = KotlinReference(RecordingLaunchReadinessEmitter())
        var arrivals = emitter.object.arrivals.makeAsyncIterator()
        let observation = observe(preparer, emitter)
        _ = await arrivals.next()
        let blocked = await arrivals.next()
        let original = try #require(blocked?.prompt)

        // When
        try await preparer.object.resolve(
            resolutionCode: "recoverLegacyStore",
            explanation: original.explanation
        )
        let failure = await arrivals.next()
        let failed = try #require(failure?.prompt)
        try await preparer.object.resolve(
            resolutionCode: "retry",
            explanation: failed.explanation
        )
        let recordCountBeforeRetry = emitter.object.records.count
        engine.update(gate: .preparing)
        let retrying = await arrivals.next()
        engine.update(gate: .blocked(block))
        let restored = await arrivals.next()
        observation.cancel()
        _ = await observation.result

        // Then
        #expect(
            original.options == [
                Option(code: "retry"),
                Option(code: "recoverLegacyStore", needsConfirmation: true, needsUnlock: true),
            ]
        )
        #expect(failed.options == original.options)
        #expect(failed.hasFailedResolution)
        #expect(recordCountBeforeRetry == 3)
        #expect(retrying == .preparing(isUpdatingData: true))
        #expect(restored?.prompt == original)
        #expect(engine.requests == [.resolveBlock(.retry, reason: block.reason)])
    }

    /// 驗證從阻擋畫面復原失敗後，在狀態頁重新檢查時也不再說明復原失敗的原因
    ///
    /// - Throws: 執行失敗，或收到的結果不是處置畫面時丟出錯誤
    @Test("從阻擋畫面復原失敗後在狀態頁重新檢查，不再說明失敗的原因")
    func prepare_復原失敗後由狀態頁重新檢查_不再說明失敗的原因() async throws {
        // Given
        let block = LaunchBlock(
            reason: .switchAborted(.backupFailed),
            legacyStore: .pending(orderCount: nil)
        )
        let engine = FakeMigrationService(status: MigrationStatus(gate: .blocked(block)))
        let failingStore: MigrationLaunchPreparer.QuarantineStore = {
            () throws(PersistenceRecoveryError) in
            throw QuarantineFailure.directoryCreation.error
        }
        let preparer = makePreparer(
            engine,
            gate: .checking,
            quarantineStore: failingStore
        )
        let emitter = KotlinReference(RecordingLaunchReadinessEmitter())
        var arrivals = emitter.object.arrivals.makeAsyncIterator()
        let observation = observe(preparer, emitter)
        _ = await arrivals.next()
        let blocked = await arrivals.next()
        let original = try #require(blocked?.prompt)
        try await preparer.object.resolve(
            resolutionCode: "recoverLegacyStore",
            explanation: original.explanation
        )
        let failure = await arrivals.next()

        // When
        engine.update(gate: .preparing)
        let rechecking = await arrivals.next()
        engine.update(gate: .blocked(block))
        let rechecked = await arrivals.next()
        observation.cancel()
        _ = await observation.result

        // Then
        #expect(failure?.prompt?.hasFailedResolution == true)
        #expect(rechecking == .preparing(isUpdatingData: true))
        #expect(rechecked?.prompt == original)
    }

    /// 驗證還在搬移時再要求一次不會重複搬移，搬移期間也不送出新的結果
    ///
    /// - Throws: 執行失敗時丟出錯誤
    @Test("還在搬移時再要求一次不會重複搬移")
    func resolve_搬移途中再要求一次_只搬移一次() async throws {
        // Given
        let log = EventLog()
        let started = Signal()
        let release = Signal()
        let engine = FakeMigrationService(status: MigrationStatus(gate: .legacyStoreUnavailable))
        let preparer = makePreparer(engine, gate: .legacyStoreUnavailable) {
            log.append("搬移檔案")
            started.send()
            await release.wait()
        }
        let emitter = KotlinReference(RecordingLaunchReadinessEmitter())
        var arrivals = emitter.object.arrivals.makeAsyncIterator()
        let observation = observe(preparer, emitter)
        _ = await arrivals.next()
        let explanation = LaunchExplanation(block: nil).text
        let firstRequest = Task {
            try await preparer.object.resolve(
                resolutionCode: "recoverLegacyStore",
                explanation: explanation
            )
        }
        await started.wait()

        // When
        try await preparer.object.resolve(
            resolutionCode: "recoverLegacyStore",
            explanation: explanation
        )
        let recordCountWhileMoving = emitter.object.records.count
        release.send()
        try await firstRequest.value
        let record = await arrivals.next()
        observation.cancel()
        _ = await observation.result

        // Then
        #expect(recordCountWhileMoving == 1)
        #expect(record == .relaunchRequired)
        #expect(log.events == ["搬移檔案"])
    }

    /// 驗證阻擋的原因在使用者確認之後已經改變，或現在不能復原時，不搬移 SwiftData 的檔案
    ///
    /// - Parameter gate: 目前的關卡
    /// - Throws: 執行失敗時丟出錯誤
    @Test(
        "確認之後原因已經改變時不搬移檔案",
        arguments: [
            .checking,
            .ready,
            .blocked(LaunchBlock(reason: .switchAborted(.backupFailed))),
            .blocked(LaunchBlock(reason: .sharedUnavailable(.fileMissing))),
            .legacyStoreUnavailable,
        ] as [MigrationStatus.LaunchGate]
    )
    func resolve_復原時原因已經改變_不搬移檔案(gate: MigrationStatus.LaunchGate) async throws {
        // Given
        let log = EventLog()
        let engine = FakeMigrationService(status: MigrationStatus(gate: gate))
        let preparer = makePreparer(engine, gate: gate) { log.append("搬移檔案") }
        let confirmed = LaunchExplanation(
            block: LaunchBlock(reason: .switchAborted(.legacyStoreUnavailable))
        )

        // When
        try await preparer.object.resolve(
            resolutionCode: "recoverLegacyStore",
            explanation: confirmed.text
        )

        // Then
        #expect(log.events.isEmpty)
        #expect(engine.requests.isEmpty)
    }

    /// 驗證讀不懂代碼或說明時丟出錯誤，不執行任何動作
    ///
    /// - Parameter example: 讀不懂的代碼或說明
    @Test("讀不懂代碼或說明時不執行", arguments: UnreadableExample.allCases)
    func resolve_讀不懂的內容_丟出錯誤且不執行(example: UnreadableExample) async {
        // Given
        let log = EventLog()
        let engine = FakeMigrationService(status: MigrationStatus(gate: .legacyStoreUnavailable))
        let preparer = makePreparer(engine, gate: .legacyStoreUnavailable) {
            log.append("搬移檔案")
        }

        // Then
        await #expect(throws: MigrationLaunchPreparer.ResolutionError.unreadable) {
            // When
            try await preparer.object.resolve(
                resolutionCode: example.code,
                explanation: example.explanation
            )
        }
        #expect(log.events.isEmpty)
        #expect(engine.requests.isEmpty)
    }
}

// MARK: - Nested Types

extension MigrationLaunchPreparerTests {

    /// 處置畫面的一個選項
    typealias Option = RecordingLaunchReadinessEmitter.Option

    /// 第一個畫面使用的關卡
    enum GateExample: CaseIterable, Sendable {

        /// 還在判斷
        case checking

        /// 正在更新資料
        case preparing

        /// 狀態檔由較新的版本寫入
        case newerState

        /// SwiftData 是主要來源卻打不開
        case legacyStoreUnavailable

        /// 遷移引擎的關卡
        var gate: MigrationStatus.LaunchGate {
            switch self {
            case .checking:
                .checking

            case .preparing:
                .preparing

            case .newerState:
                .blocked(LaunchBlock(reason: .newerState))

            case .legacyStoreUnavailable:
                .legacyStoreUnavailable
            }
        }

        /// 預期交給共用模組的結果
        var record: RecordingLaunchReadinessEmitter.Record {
            switch self {
            case .checking:
                .preparing(isUpdatingData: false)

            case .preparing:
                .preparing(isUpdatingData: true)

            case .newerState:
                .needsResolution(
                    RecordingLaunchReadinessEmitter.Prompt(
                        options: [],
                        explanation: LaunchExplanation(
                            block: LaunchBlock(reason: .newerState)
                        ).text
                    )
                )

            case .legacyStoreUnavailable:
                .needsResolution(
                    RecordingLaunchReadinessEmitter.Prompt(
                        options: [Option(code: "recoverLegacyStore", needsConfirmation: true)],
                        explanation: LaunchExplanation(block: nil).text
                    )
                )
            }
        }
    }

    /// 阻擋畫面的內容與預期的選項
    enum BlockExample: CaseIterable, Sendable {

        /// 共用資料庫不能使用
        case sharedUnavailable

        /// SwiftData 讀不出來，切換沒有完成
        case legacyStoreUnreadable

        /// SwiftData 沒有訂單，可以還原；上次選的動作沒有做完
        case legacyStoreEmpty

        /// SwiftData 已經退役，由使用者決定怎麼開始
        case legacyStoreRetired

        /// 空間不足
        case insufficientSpace

        /// 切換沒有完成
        case switchAborted

        /// 狀態檔讀不到，不知道哪一份是最新的
        case stateFileUnreadable

        /// 已經切換，退役的紀錄寫不進去
        case retirementNotRecorded

        /// 阻擋畫面的內容
        var block: LaunchBlock {
            switch self {
            case .sharedUnavailable:
                LaunchBlock(
                    reason: .sharedUnavailable(.fileMissing),
                    legacyStore: retiredStore
                )

            case .legacyStoreUnreadable:
                LaunchBlock(
                    reason: .switchAborted(.legacyStoreUnavailable),
                    legacyStore: .pending(orderCount: nil)
                )

            case .legacyStoreEmpty:
                LaunchBlock(
                    reason: .legacyStoreEmpty(canRestore: true),
                    legacyStore: .pending(orderCount: 0),
                    sharedOrderCount: 120,
                    hasFailedResolution: true
                )

            case .legacyStoreRetired:
                LaunchBlock(reason: .legacyStoreRetired, legacyStore: retiredStore)

            case .insufficientSpace:
                LaunchBlock(reason: .insufficientSpace(requiredByteCount: 48_000_000))

            case .switchAborted:
                LaunchBlock(
                    reason: .switchAborted(.insufficientSpace),
                    legacyStore: .pending(orderCount: 3)
                )

            case .stateFileUnreadable:
                LaunchBlock(reason: .stateFileUnreadable(canRebuildFromLedger: false))

            case .retirementNotRecorded:
                LaunchBlock(reason: .retirementNotRecorded, sharedOrderCount: 3)
            }
        }

        /// 已經退役而檔案還在的 SwiftData
        private var retiredStore: LegacyStoreSummary {
            .retired(dataThrough: EpochMilliseconds(1_803_722_400_000), isStored: true)
        }

        /// 預期的選項，順序和畫面的按鈕相同
        var options: [Option] {
            switch self {
            case .sharedUnavailable:
                [
                    Option(code: "retry"),
                    makeLockedOption("moveSharedLedgerAside"),
                ]

            case .legacyStoreUnreadable:
                [
                    Option(code: "retry"),
                    makeLockedOption("recoverLegacyStore"),
                ]

            case .legacyStoreEmpty:
                [
                    Option(code: "restoreFromSharedStore", needsUnlock: true),
                    makeLockedOption("moveSharedLedgerAside"),
                ]

            case .legacyStoreRetired:
                [makeLockedOption("startEmpty"), makeLockedOption("importRetiredStore")]

            case .stateFileUnreadable:
                [Option(code: "retry"), makeLockedOption("continueWithLocalData")]

            case .insufficientSpace, .switchAborted, .retirementNotRecorded:
                [Option(code: "retry")]
            }
        }

        /// 預期是否可以打開資料遷移狀態頁
        var offersMigrationStatus: Bool {
            self == .switchAborted || self == .legacyStoreUnreadable
        }

        /// 預期鎖定時是否先隱藏內容；只有復原畫面會顯示資料截止的日期
        var hidesContentWhileLocked: Bool {
            self == .legacyStoreRetired
        }

        /// 建立要再確認而且要先解鎖的選項
        ///
        /// - Parameter code: 處置代碼
        /// - Returns: 處置畫面的選項
        private func makeLockedOption(_ code: String) -> Option {
            Option(code: code, needsConfirmation: true, needsUnlock: true)
        }
    }

    /// 搬移 SwiftData 檔案失敗的原因
    enum QuarantineFailure: CaseIterable, Sendable {

        /// 建立備份目錄失敗
        case directoryCreation

        /// 找不到 Application Support
        case directoryResolution

        /// 搬移其中一個檔案失敗
        case fileMove

        /// 搬移時丟出的錯誤
        var error: PersistenceRecoveryError {
            switch self {
            case .directoryCreation:
                .directoryCreationFailed(underlying: underlyingError)

            case .directoryResolution:
                .directoryResolutionFailed(underlying: underlyingError)

            case .fileMove:
                .fileMoveFailed(fileName: "BuyLedger.store", underlying: underlyingError)
            }
        }

        /// 系統原本丟出的錯誤
        var underlyingError: NSError {
            NSError(
                domain: NSCocoaErrorDomain,
                code: 512,
                userInfo: [NSLocalizedDescriptionKey: "Backup could not be created."]
            )
        }

        /// 預期畫面顯示的原因
        var expectedReason: String {
            switch self {
            case .directoryCreation, .directoryResolution:
                "Backup could not be created."

            case .fileMove:
                "BuyLedger.store: Backup could not be created."
            }
        }
    }

    /// 讀不懂的代碼或說明
    enum UnreadableExample: CaseIterable, Sendable {

        /// 不認得的代碼
        case code

        /// 不是說明的文字
        case explanation

        /// 交給引擎的動作沒有阻擋原因
        case missingReason

        /// 處置代碼
        var code: String {
            switch self {
            case .code:
                "unknown"

            case .explanation:
                "recoverLegacyStore"

            case .missingReason:
                "retry"
            }
        }

        /// 說明的文字
        var explanation: String {
            switch self {
            case .code, .missingReason:
                LaunchExplanation(block: nil).text

            case .explanation:
                "不是說明"
            }
        }
    }
}

// MARK: - Private Method

private extension MigrationLaunchPreparerTests {

    /// 建立使用替身引擎的啟動準備
    ///
    /// - Parameters:
    ///   - engine: 替身引擎
    ///   - gate: 第一個畫面使用的關卡
    ///   - quarantineStore: 搬移 SwiftData 檔案的方式，預設不做事
    /// - Returns: 還沒開始觀察的啟動準備
    func makePreparer(
        _ engine: FakeMigrationService,
        gate: MigrationStatus.LaunchGate,
        quarantineStore: @escaping MigrationLaunchPreparer.QuarantineStore = {}
    ) -> KotlinReference<MigrationLaunchPreparer> {
        KotlinReference(
            MigrationLaunchPreparer(
                migrationService: engine.service,
                initialGate: gate,
                quarantineStore: quarantineStore
            )
        )
    }

    /// 開始觀察啟動準備
    ///
    /// - Parameters:
    ///   - preparer: 啟動準備
    ///   - emitter: 記下結果的接收端
    /// - Returns: 取消就停止觀察的工作
    func observe(
        _ preparer: KotlinReference<MigrationLaunchPreparer>,
        _ emitter: KotlinReference<RecordingLaunchReadinessEmitter>
    ) -> Task<Void, any Error> {
        Task { try await preparer.object.observe(emitter: emitter.object) }
    }
}
