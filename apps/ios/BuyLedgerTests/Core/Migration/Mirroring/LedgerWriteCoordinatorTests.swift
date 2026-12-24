//
//  LedgerWriteCoordinatorTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `LedgerWriteCoordinator` 的單元測試
final class LedgerWriteCoordinatorTests: Sendable {

    // MARK: - Properties

    /// 放序號檔的暫存目錄
    private let directory: URL

    /// 寫入協調者使用的序號檔
    private let stateStore: MigrationStateStore

    /// 共用模組的寫入器，資料庫沒有開啟
    private let writer: KotlinReference<SharedData.LedgerWriter>

    /// 依發生的順序記下兩邊的寫入
    private let log = EventLog()

    // MARK: - Init

    /// 建立暫存目錄，序號檔記錄兩邊到第 5 筆都相同
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    init() throws {
        let ledgerDirectory = try TemporaryLedgerDirectory()
        directory = ledgerDirectory.locations.rootDirectory
        let content = #"{"writeIntentSequence": 5, "secondaryAppliedSequence": 5}"#
        try Data(content.utf8).write(
            to: MigrationStateStoreTestSupport.sequenceFileURL(in: directory)
        )
        stateStore = MigrationStateStoreTestSupport.makeStore(in: directory)
        writer = KotlinReference(
            SharedLedgerTestSupport.makeEnvironment(in: ledgerDirectory).ledgerWriter()
        )
    }

    deinit {
        MigrationStateStoreTestSupport.removeDirectory(directory)
    }

    // MARK: - 寫入的順序

    /// 驗證同時開始的寫入不交錯，重做的順序等於主要來源完成的順序
    @Test
    func write_同時開始多筆_主要來源不交錯且重做的順序相同() async {
        // Given
        let coordinator = makeCoordinator()
        _ = await coordinator.startIfTrusted()

        // When
        await withTaskGroup(of: Void.self) { group in
            for index in 1...20 {
                group.addTask { [self] in
                    await write("\(index)", through: coordinator) {
                        await Task.yield()
                    }
                }
            }
        }
        await coordinator.waitUntilIdle()

        // Then
        let primaryEvents = log.events.filter { !$0.hasPrefix("重做") }
        let finishedNames = primaryEvents.filter { $0.hasPrefix("完成") }.map { $0.dropFirst(2) }
        let expectedPrimaryEvents = finishedNames.flatMap { ["開始\($0)", "完成\($0)"] }
        let repeatedNames = log.events.filter { $0.hasPrefix("重做") }.map { $0.dropFirst(2) }
        #expect(finishedNames.count == 20)
        #expect(primaryEvents == expectedPrimaryEvents)
        #expect(repeatedNames == finishedNames)
        #expect(stateStore.sequences == MigrationSequences(writeIntent: 25, secondaryApplied: 25))
    }

    /// 驗證寫入結束就返回，不等重做
    @Test
    func finishWrite_重做還沒結束_已經返回() async {
        // Given
        let coordinator = makeCoordinator()
        _ = await coordinator.startIfTrusted()
        let hasReturned = Signal()

        // When
        await write("1", through: coordinator, repeating: { await hasReturned.wait() })
        let eventsAtReturn = log.events
        hasReturned.send()
        await coordinator.waitUntilIdle()

        // Then
        #expect(eventsAtReturn == ["開始1", "完成1"])
        #expect(log.events == ["開始1", "完成1", "重做1"])
    }

    /// 驗證重做永遠不返回時，之後的存檔與取快照的讀取都照常完成
    @Test
    func write_重做永遠不返回_之後的存檔與快照的讀取仍完成() async {
        // Given
        let coordinator = makeCoordinator()
        _ = await coordinator.startIfTrusted()
        let neverSent = Signal()
        await write("1", through: coordinator, repeating: { await neverSent.wait() })

        // When
        await write("2", through: coordinator)
        let hasRead = Signal()
        let snapshot = Task { [log] in
            await coordinator.takeSnapshot {
                log.append("讀取")
                hasRead.send()
            }
        }
        await hasRead.wait()
        await write("3", through: coordinator)

        // Then
        #expect(
            log.events.filter { !$0.hasPrefix("重做") }
                == ["開始1", "完成1", "開始2", "完成2", "讀取", "開始3", "完成3"]
        )
        neverSent.send()
        _ = await snapshot.value
    }

    // MARK: - 寫入的許可

    /// 驗證還沒開始重做時只寫主要來源，並留下兩邊可能不同的紀錄
    @Test
    func write_只寫主要來源_不重做並記錄缺口() async {
        // Given
        let coordinator = makeCoordinator()

        // When
        await write("1", through: coordinator)
        await coordinator.waitUntilIdle()

        // Then
        #expect(log.events == ["開始1", "完成1"])
        #expect(coordinator.suspicion == .lostWrites)
        #expect(stateStore.sequences == MigrationSequences(writeIntent: 6, secondaryApplied: 5))
    }

    /// 驗證開始寫主要來源時序號已經存檔，寫完就終止也看得出有寫入沒有重做
    @Test
    func beginWrite_寫入之前_序號已經存檔() async {
        // Given
        let coordinator = makeCoordinator()
        _ = await coordinator.startIfTrusted()
        let sequences = LockIsolated<MigrationSequences?>(nil)

        // When
        await write("1", through: coordinator) { [directory] in
            sequences.setValue(MigrationStateStoreTestSupport.makeStore(in: directory).sequences)
        }
        await coordinator.waitUntilIdle()

        // Then
        #expect(sequences.value == MigrationSequences(writeIntent: 6, secondaryApplied: 5))
    }

    /// 驗證存檔還在準備、沒有進入寫入器時也等它結束，進入背景時才不會提早交還時間
    ///
    /// - Throws: 寫入失敗或等待被取消時丟出錯誤
    @Test(.timeLimit(.minutes(1)))
    func waitUntilIdle_存檔還沒進入寫入器_等它結束() async throws {
        // Given
        let mirroring = LedgerMirroring(
            coordinator: makeCoordinator(),
            requestComparison: {},
            requestPhotoRepair: { _ in }
        )
        let hasStarted = Signal()
        let canFinish = Signal()
        let write = Task { [log] in
            try await mirroring.writeRunner.run { () async throws(SharedLedgerError) in
                hasStarted.send()
                await canFinish.wait()
                log.append("存檔結束")
            }
        }
        await hasStarted.wait()

        // When
        let waiting = Task { [log] in
            await mirroring.coordinator.waitUntilIdle()
            log.append("等待結束")
        }
        // 給沒有等待的實作時間先返回，才看得出錯誤
        try await Task.sleep(for: .milliseconds(50))
        canFinish.send()
        try await write.value
        await waiting.value

        // Then
        #expect(log.events == ["存檔結束", "等待結束"])
    }

    /// 驗證主要來源沒有寫入時不重做，也不留下疑點
    ///
    /// - Parameter startsMirroring: 是否已經開始重做
    @Test(arguments: [true, false])
    func finishWrite_沒有寫入_不留下疑點(startsMirroring: Bool) async {
        // Given
        let coordinator = makeCoordinator()
        if startsMirroring {
            _ = await coordinator.startIfTrusted()
        }

        // When
        await finishWithoutChange(through: coordinator)
        await coordinator.waitUntilIdle()

        // Then
        #expect(coordinator.suspicion == nil)
        #expect(stateStore.sequences == MigrationSequences(writeIntent: 6, secondaryApplied: 6))
    }

    /// 驗證沒有寫入的一筆不會讓還沒重做的前一筆先被算成處理完
    @Test
    func finishWrite_前一筆還沒重做而這筆沒有寫入_已套用的序號不前進() async {
        // Given
        let coordinator = makeCoordinator()
        _ = await coordinator.startIfTrusted()
        let mayRepeat = Signal()
        await write("1", through: coordinator, repeating: { await mayRepeat.wait() })

        // When
        await finishWithoutChange(through: coordinator)
        let sequencesBeforeRepeat = stateStore.sequences
        mayRepeat.send()
        await coordinator.waitUntilIdle()

        // Then
        #expect(sequencesBeforeRepeat == MigrationSequences(writeIntent: 7, secondaryApplied: 5))
        #expect(stateStore.sequences == MigrationSequences(writeIntent: 7, secondaryApplied: 7))
    }

    // MARK: - 只寫 SwiftData

    /// 驗證只寫 SwiftData 時交回它的結果，序號在寫入之前存檔，並留下兩邊不同的紀錄
    ///
    /// - Parameter startsMirroring: 是否已經開始重做
    /// - Throws: 寫入失敗時丟出錯誤
    @Test(arguments: [true, false])
    func writeLegacyOnly_寫入成功_交回結果並留下缺口(startsMirroring: Bool) async throws {
        // Given
        let coordinator = makeCoordinator()
        if startsMirroring {
            _ = await coordinator.startIfTrusted()
        }

        // When
        let sequences = try await coordinator.writeLegacyOnly {
            [directory] () async throws(SharedLedgerError) in
            MigrationStateStoreTestSupport.makeStore(in: directory).sequences
        }
        await coordinator.waitUntilIdle()

        // Then
        #expect(sequences == MigrationSequences(writeIntent: 6, secondaryApplied: 5))
        #expect(coordinator.suspicion == .lostWrites)
        #expect(stateStore.sequences == MigrationSequences(writeIntent: 6, secondaryApplied: 5))
    }

    /// 驗證只寫 SwiftData 而失敗時交回原本的錯誤，確定沒有寫入才不留下疑點
    ///
    /// - Parameters:
    ///   - failure: 寫入的錯誤
    ///   - suspicion: 預期的疑點
    @Test(
        arguments: [
            (.failed(diagnosticCode: "saveFailed"), nil),
            (.interrupted, .lostWrites),
        ] as [(SharedLedgerError, MirrorSequenceTracker.Suspicion?)]
    )
    func writeLegacyOnly_寫入失敗_確定沒有寫入才不留下疑點(
        failure: SharedLedgerError,
        suspicion: MirrorSequenceTracker.Suspicion?
    ) async {
        // Given
        let coordinator = makeCoordinator()
        _ = await coordinator.startIfTrusted()

        // When
        let error = await #expect(throws: SharedLedgerError.self) {
            try await coordinator.writeLegacyOnly { () async throws(SharedLedgerError) -> Void in
                throw failure
            }
        }
        await coordinator.waitUntilIdle()

        // Then
        #expect(error == failure)
        #expect(coordinator.suspicion == suspicion)
    }

    /// 驗證呼叫端已經被取消時照樣寫完，並收到真正的結果
    ///
    /// - Throws: 寫入失敗時丟出錯誤
    @Test
    func writeLegacyOnly_呼叫端已取消_照樣寫完() async throws {
        // Given
        let coordinator = makeCoordinator()
        let isCancelled = Signal()
        let caller = Task {
            await isCancelled.wait()
            return try await coordinator.writeLegacyOnly {
                () async throws(SharedLedgerError) in
                Task.isCancelled
            }
        }

        // When
        caller.cancel()
        isCancelled.send()
        let hasInheritedCancellation = try await caller.value

        // Then
        #expect(!hasInheritedCancellation)
        #expect(coordinator.suspicion == .lostWrites)
    }

    // MARK: - 許可的改變

    /// 驗證有疑點時不直接開始重做
    @Test
    func startIfTrusted_上次有寫入沒有重做_不開始() async throws {
        // Given
        try stateStore.recordWriteIntent(6)
        let coordinator = makeCoordinator()

        // When
        let hasStarted = await coordinator.startIfTrusted()

        // Then
        #expect(!hasStarted)
        #expect(coordinator.permission == .primaryOnly)
        #expect(coordinator.suspicion == .lostWrites)
    }

    /// 驗證標記為可能不同之後留下疑點並存檔，之後的寫入照常重做，疑點仍在
    @Test
    func markUnverified_兩邊原本相同_留下疑點直到比對() async {
        // Given
        let coordinator = makeCoordinator()
        _ = await coordinator.startIfTrusted()

        // When
        await coordinator.markUnverified()
        let sequencesAfterMark = stateStore.sequences
        await write("1", through: coordinator)
        await coordinator.waitUntilIdle()

        // Then
        #expect(sequencesAfterMark == MigrationSequences(writeIntent: 6, secondaryApplied: 5))
        #expect(log.events == ["開始1", "完成1", "重做1"])
        #expect(coordinator.suspicion == .lostWrites)
    }

    /// 驗證可以指定主要來源，沒有指定時是 SwiftData
    @Test
    func use_共用資料庫_改變主要來源() async {
        // Given
        let coordinator = makeCoordinator()
        let initialStore = coordinator.primaryStore

        // When
        await coordinator.use(.shared)

        // Then
        #expect(initialStore == .swiftData)
        #expect(coordinator.primaryStore == .shared)
    }

    // MARK: - 重做的結果

    /// 驗證重做的結果決定疑點與存檔的內容
    ///
    /// - Parameters:
    ///   - outcome: 重做的結果
    ///   - suspicion: 預期的疑點
    ///   - sequences: 預期的序號檔內容
    @Test(
        arguments: [
            (.same, nil, MigrationSequences(writeIntent: 6, secondaryApplied: 6)),
            (
                .different(
                    ReturnedContentDifference(
                        legacyCode: "succeeded",
                        sharedCode: "saveFailed",
                        fieldNames: []
                    )
                ),
                .difference,
                MigrationSequences(writeIntent: 6, secondaryApplied: 6, unresolvedMismatch: 6)
            ),
            (.unknown, .lostWrites, MigrationSequences(writeIntent: 6, secondaryApplied: 5)),
        ] as [(MirroredWriteOutcome, MirrorSequenceTracker.Suspicion?, MigrationSequences)]
    )
    func write_重做結束_疑點與序號檔符合結果(
        outcome: MirroredWriteOutcome,
        suspicion: MirrorSequenceTracker.Suspicion?,
        sequences: MigrationSequences
    ) async {
        // Given
        let coordinator = makeCoordinator()
        _ = await coordinator.startIfTrusted()

        // When
        await writer.recordWrite(through: coordinator, replaying: outcome)
        await coordinator.waitUntilIdle()

        // Then
        #expect(coordinator.suspicion == suspicion)
        #expect(stateStore.sequences == sequences)
    }

    // MARK: - 取快照

    /// 驗證寫入還沒完成時要求快照，會等它完成才讀，並把它算在快照內
    @Test
    func takeSnapshot_有寫入還沒完成_等它完成才讀取() async {
        // Given
        let coordinator = makeCoordinator()
        let writeStarted = Signal()
        let writeMayFinish = Signal()
        let runningWrite = Task { [self] in
            await write("1", through: coordinator) {
                writeStarted.send()
                await writeMayFinish.wait()
            }
        }
        await writeStarted.wait()

        // When
        // 立刻執行到第一個等待，讀取已經排在寫入的後面
        let snapshot = Task.immediate { [log] in
            await coordinator.takeSnapshot { log.events }
        }
        writeMayFinish.send()
        await runningWrite.value

        // Then
        let result = await snapshot.value
        #expect(result.content == ["開始1", "完成1"])
        #expect(result.baseline == 6)
        #expect(result.suspicion == .lostWrites)
    }

    /// 驗證取快照之後的寫入留到恢復才依序重做，結清後沒有疑點
    @Test
    func resume_取快照後有寫入_恢復後才依序重做() async {
        // Given
        let coordinator = makeCoordinator()
        await write("1", through: coordinator)
        let snapshot = await coordinator.takeSnapshot {}
        await write("2", through: coordinator)
        await write("3", through: coordinator)
        await coordinator.waitUntilIdle()
        let eventsWhileHolding = log.events
        let permissionWhileHolding = coordinator.permission

        // When
        await coordinator.resume(settlingThrough: snapshot.baseline)
        await coordinator.waitUntilIdle()

        // Then
        #expect(permissionWhileHolding == .holding)
        #expect(!eventsWhileHolding.contains { $0.hasPrefix("重做") })
        #expect(log.events.suffix(2) == ["重做2", "重做3"])
        #expect(coordinator.permission == .shadow)
        #expect(coordinator.suspicion == nil)
        #expect(stateStore.sequences == MigrationSequences(writeIntent: 8, secondaryApplied: 8))
    }

    /// 驗證還沒恢復時再取一次快照，留在佇列的寫入會先重做完
    @Test
    func takeSnapshot_還沒恢復時再取一次_先重做留在佇列的寫入() async {
        // Given
        let coordinator = makeCoordinator()
        _ = await coordinator.startIfTrusted()
        _ = await coordinator.takeSnapshot {}
        await write("1", through: coordinator)

        // When
        let snapshot = await coordinator.takeSnapshot {}
        let eventsAtSnapshot = log.events
        await write("2", through: coordinator)
        await coordinator.waitUntilIdle()

        // Then
        #expect(eventsAtSnapshot == ["開始1", "完成1", "重做1"])
        #expect(snapshot.baseline == 6)
        #expect(snapshot.suspicion == nil)
        #expect(log.events == ["開始1", "完成1", "重做1", "開始2", "完成2"])
    }

    /// 驗證反覆恢復再取快照時，每一次快照之後的寫入都留在佇列，恢復之後才重做
    @Test
    func takeSnapshot_反覆恢復再取快照_每次之後的寫入都留在佇列() async {
        // Given
        let coordinator = makeCoordinator()
        _ = await coordinator.startIfTrusted()
        var repeatedCounts: [Int] = []

        // When
        for index in 1...20 {
            _ = await coordinator.takeSnapshot {}
            await write("\(index)", through: coordinator)
            await coordinator.waitUntilIdle()
            repeatedCounts.append(log.events.count { $0.hasPrefix("重做") })
            await coordinator.resume(settlingThrough: nil)
            await coordinator.waitUntilIdle()
        }

        // Then
        #expect(repeatedCounts == Array(0..<20))
    }

    /// 驗證讀取失敗時交回錯誤，許可不變
    @Test
    func takeSnapshot_讀取失敗_許可不變() async {
        // Given
        let coordinator = makeCoordinator()
        _ = await coordinator.startIfTrusted()

        // When
        let failure = SharedLedgerError.failed(diagnosticCode: "readFailed")
        let error = await #expect(throws: SharedLedgerError.self) {
            try await coordinator.takeSnapshot { () async throws(SharedLedgerError) -> Void in
                throw failure
            }
        }
        await write("1", through: coordinator)
        await coordinator.waitUntilIdle()

        // Then
        #expect(error == failure)
        #expect(coordinator.permission == .shadow)
        #expect(log.events == ["開始1", "完成1", "重做1"])
    }

    /// 驗證結清只到快照為止，之後才發生的不同仍然保留
    @Test
    func resume_快照之後才出現不同_疑點保留() async {
        // Given
        let coordinator = makeCoordinator()
        _ = await coordinator.startIfTrusted()
        let firstSnapshot = await coordinator.takeSnapshot {}
        await writer.recordWrite(
            through: coordinator,
            replaying: .different(
                ReturnedContentDifference(
                    legacyCode: "saveFailed",
                    sharedCode: "succeeded",
                    fieldNames: []
                )
            )
        )
        _ = await coordinator.takeSnapshot {}

        // When
        await coordinator.resume(settlingThrough: firstSnapshot.baseline)

        // Then
        #expect(coordinator.suspicion == .difference)
        #expect(
            stateStore.sequences
                == MigrationSequences(
                    writeIntent: 6,
                    secondaryApplied: 6,
                    unresolvedMismatch: 6
                )
        )
    }

    // MARK: - 停止

    /// 驗證停止時丟棄留在佇列的寫入並記錄缺口，之後只寫主要來源
    @Test
    func stop_佇列還有寫入_丟棄並記錄缺口() async {
        // Given
        let coordinator = makeCoordinator()
        _ = await coordinator.startIfTrusted()
        _ = await coordinator.takeSnapshot {}
        await write("1", through: coordinator)

        // When
        await coordinator.stop()
        let suspicionAfterStop = coordinator.suspicion
        let sequencesAfterStop = stateStore.sequences
        await write("2", through: coordinator)
        await coordinator.waitUntilIdle()

        // Then
        #expect(suspicionAfterStop == .lostWrites)
        #expect(sequencesAfterStop == MigrationSequences(writeIntent: 6, secondaryApplied: 5))
        #expect(log.events == ["開始1", "完成1", "開始2", "完成2"])
        #expect(coordinator.permission == .primaryOnly)
    }

    /// 驗證停止會等重做中的一筆結束，返回之後才可以清空第二個資料庫
    @Test
    func stop_重做中的寫入還沒結束_等它結束才返回() async {
        // Given
        let coordinator = makeCoordinator()
        _ = await coordinator.startIfTrusted()
        let repeatStarted = Signal()
        let repeatMayFinish = Signal()
        await write(
            "1",
            through: coordinator,
            repeating: {
                repeatStarted.send()
                await repeatMayFinish.wait()
            }
        )
        await repeatStarted.wait()

        // When
        // 立刻執行到第一個等待，停止已經排在下一筆寫入的前面
        let stopping = Task.immediate { [log] in
            await coordinator.stop()
            log.append("已停止")
        }
        await write("2", through: coordinator)
        repeatMayFinish.send()
        await stopping.value

        // Then
        #expect(log.events == ["開始1", "完成1", "開始2", "完成2", "重做1", "已停止"])
    }

    // MARK: - 終止之後

    /// 驗證還沒重做就終止時，下次建立會看出有寫入沒有重做
    @Test
    func init_上次還沒重做就終止_視為有寫入沒有重做() async {
        // Given
        let coordinator = makeCoordinator()
        _ = await coordinator.startIfTrusted()
        _ = await coordinator.takeSnapshot {}
        await write("1", through: coordinator)

        // When
        let relaunched = LedgerWriteCoordinator(
            stateStore: MigrationStateStoreTestSupport.makeStore(in: directory),
            writer: writer
        )

        // Then
        #expect(relaunched.suspicion == .lostWrites)
    }

    /// 驗證遺失一筆之後，後面的寫入套用成功也不會蓋掉遺失的紀錄
    @Test
    func resume_遺失一筆後又套用一筆_再次啟動仍看得出遺失() async throws {
        // Given
        try stateStore.recordWriteIntent(6)
        let coordinator = makeCoordinator()
        _ = await coordinator.takeSnapshot {}
        await write("1", through: coordinator)
        _ = await coordinator.takeSnapshot {}

        // When
        let relaunched = LedgerWriteCoordinator(
            stateStore: MigrationStateStoreTestSupport.makeStore(in: directory),
            writer: writer
        )

        // Then
        #expect(log.events == ["開始1", "完成1", "重做1"])
        #expect(relaunched.suspicion == .lostWrites)
    }

    // MARK: - 排他區段內的誤用

    /// 驗證在排他區段內啟動而不等待的工作不算在區段內執行，之後呼叫控制方法不會被當成誤用
    @Test
    func startOutside_在排他區段內啟動_不算在區段內執行() async {
        // Given
        let (results, continuation) = AsyncStream.makeStream(of: Bool.self)

        // When
        await writer.performExclusively {
            LedgerExclusiveWork.startOutside {
                continuation.yield(LedgerExclusiveWork.isInside)
                continuation.finish()
            }
        }

        // Then
        var values: [Bool] = []
        for await value in results {
            values.append(value)
        }
        #expect(values == [false])
    }

    /// 驗證在排他區段內呼叫任何一個控制方法都回報誤用，不會無聲卡住
    ///
    /// - Parameter method: 要呼叫的控制方法
    @Test(.timeLimit(.minutes(1)), arguments: ControlMethod.allCases)
    func requireOutside_在排他區段內呼叫控制方法_回報誤用(method: ControlMethod) async {
        // Given
        let coordinator = makeCoordinator()
        let misuses = EventLog()
        let call = LockIsolated<Task<Void, Never>?>(nil)

        // When
        await writer.performExclusively {
            // 不在區段內等待：測試的回報不會中止，等下去才會卡住
            call.setValue(
                Task {
                    await LedgerExclusiveWork.$reportMisuse.withValue({ misuses.append($0) }) {
                        await method.call(on: coordinator)
                    }
                }
            )
        }
        await call.value?.value

        // Then
        #expect(misuses.events.count == 1)
    }

    /// 驗證在排他區段內等到閒置時，即使還有存檔在進行也先回報誤用，不會先等那筆存檔
    @Test(.timeLimit(.minutes(1)))
    func waitUntilIdle_在排他區段內而有進行中的存檔_先回報誤用() async {
        // Given
        let coordinator = makeCoordinator()
        let misuses = EventLog()
        let call = LockIsolated<Task<Void, Never>?>(nil)
        coordinator.pendingWrites.begin()

        // When
        await writer.performExclusively {
            call.setValue(
                Task {
                    // 收到回報才結束存檔：順序相反時會一直等下去
                    let report: @Sendable (String) -> Void = { message in
                        misuses.append(message)
                        coordinator.pendingWrites.end()
                    }
                    await LedgerExclusiveWork.$reportMisuse.withValue(report) {
                        await coordinator.waitUntilIdle()
                    }
                }
            )
        }
        await call.value?.value

        // Then
        #expect(misuses.events.count == 1)
    }
}

// MARK: - Nested Types

extension LedgerWriteCoordinatorTests {

    /// 等待寫入器的鎖的控制方法
    enum ControlMethod: CaseIterable, Sendable {

        /// 指定主要來源
        case use

        /// 記下兩邊可能不同
        case markUnverified

        /// 只寫 SwiftData
        case writeLegacyOnly

        /// 開始重做
        case startIfTrusted

        /// 取快照
        case takeSnapshot

        /// 恢復重做
        case resume

        /// 停止重做
        case stop

        /// 確認兩邊相同
        case settle

        /// 等到閒置
        case waitUntilIdle

        /// 呼叫這個方法
        ///
        /// - Parameter coordinator: 要呼叫的協調者
        func call(on coordinator: LedgerWriteCoordinator) async {
            switch self {
            case .use:
                await coordinator.use(.shared)

            case .markUnverified:
                await coordinator.markUnverified()

            case .writeLegacyOnly:
                let write: @Sendable () async throws(SharedLedgerError) -> Void = {}
                try? await coordinator.writeLegacyOnly(write) // 沒有內容，不會失敗

            case .startIfTrusted:
                _ = await coordinator.startIfTrusted()

            case .takeSnapshot:
                _ = await coordinator.takeSnapshot {}

            case .resume:
                await coordinator.resume(settlingThrough: nil)

            case .stop:
                await coordinator.stop()

            case .settle:
                await coordinator.settle()

            case .waitUntilIdle:
                await coordinator.waitUntilIdle()
            }
        }
    }
}

// MARK: - Private Method

private extension LedgerWriteCoordinatorTests {

    /// 建立從序號檔的內容開始的協調者
    ///
    /// - Returns: 還沒開始重做的協調者
    func makeCoordinator() -> LedgerWriteCoordinator {
        LedgerWriteCoordinator(stateStore: stateStore, writer: writer)
    }

    /// 代替寫入器的掛勾寫入一筆，兩邊各記下開始、完成與重做
    ///
    /// - Parameters:
    ///   - name: 這一筆的名稱
    ///   - coordinator: 要經過的協調者
    ///   - primary: 主要來源開始與完成之間做的事
    ///   - secondary: 重做時先做的事
    func write(
        _ name: String,
        through coordinator: LedgerWriteCoordinator,
        writing primary: @escaping @Sendable () async -> Void = {},
        repeating secondary: @escaping @Sendable () async -> Void = {}
    ) async {
        await writer.performExclusively { [log] in
            let sequence = coordinator.beginWrite()
            log.append("開始\(name)")
            await primary()
            log.append("完成\(name)")
            coordinator.finishWrite(sequence) {
                await secondary()
                log.append("重做\(name)")
                return .same
            }
        }
    }

    /// 代替寫入器的掛勾結束一筆沒有改變資料的寫入
    ///
    /// - Parameter coordinator: 要經過的協調者
    func finishWithoutChange(through coordinator: LedgerWriteCoordinator) async {
        await writer.performExclusively {
            coordinator.finishWrite(coordinator.beginWrite(), replay: nil)
        }
    }
}
