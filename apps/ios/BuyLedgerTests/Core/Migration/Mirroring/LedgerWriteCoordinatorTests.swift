//
//  LedgerWriteCoordinatorTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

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

    /// 依發生的順序記下兩邊的寫入
    private let log = EventLog()

    // MARK: - Init

    /// 建立暫存目錄，序號檔記錄兩邊到第 5 筆都相同
    ///
    /// - Throws: 暫存目錄建立或寫檔失敗時丟出錯誤
    init() throws {
        directory = try MigrationStateStoreTestSupport.makeDirectory()
        let content = #"{"writeIntentSequence": 5, "secondaryAppliedSequence": 5}"#
        try Data(content.utf8).write(
            to: MigrationStateStoreTestSupport.sequenceFileURL(in: directory)
        )
        stateStore = MigrationStateStoreTestSupport.makeStore(in: directory)
    }

    deinit {
        MigrationStateStoreTestSupport.removeDirectory(directory)
    }

    // MARK: - 寫入的順序

    // spectra-scenario: shadow-dual-write / Two concurrent writes
    /// 驗證同時開始的寫入不交錯，重做的順序等於主要來源完成的順序
    @Test
    func write_同時開始多筆_主要來源不交錯且重做的順序相同() async {
        // Given
        let coordinator = LedgerWriteCoordinator(stateStore: stateStore)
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

    // spectra-scenario: shadow-dual-write / Saving an order during the shadow period
    /// 驗證主要來源寫完就返回，不等重做
    @Test
    func write_重做還沒結束_已經返回主要來源的結果() async {
        // Given
        let coordinator = LedgerWriteCoordinator(stateStore: stateStore)
        _ = await coordinator.startIfTrusted()
        let hasReturned = Signal()

        // When
        let value = await coordinator.write(
            primary: { 42 },
            secondary: { [log] value in
                await hasReturned.wait()
                log.append("重做\(value)")
                return .same
            },
            onUnknownOutcome: {}
        )
        let eventsAtReturn = log.events
        hasReturned.send()
        await coordinator.waitUntilIdle()

        // Then
        #expect(value == 42)
        #expect(eventsAtReturn == [])
        #expect(log.events == ["重做42"])
    }

    /// 驗證呼叫端被取消時，兩邊的寫入照樣做完
    @Test
    func write_呼叫端已取消_兩邊照樣寫完() async {
        // Given
        let coordinator = LedgerWriteCoordinator(stateStore: stateStore)
        _ = await coordinator.startIfTrusted()
        let isCancelled = Signal()
        let caller = Task { [self] in
            await isCancelled.wait()
            await write("1", through: coordinator)
        }

        // When
        caller.cancel()
        isCancelled.send()
        await caller.value
        await coordinator.waitUntilIdle()

        // Then
        #expect(log.events == ["開始1", "完成1", "重做1"])
    }

    // spectra-scenario: shadow-dual-write / The shared repository does not return
    /// 驗證重做永遠不返回時，之後的存檔與取快照的讀取都照常完成
    @Test
    func write_重做永遠不返回_之後的存檔與快照的讀取仍完成() async {
        // Given
        let coordinator = LedgerWriteCoordinator(stateStore: stateStore)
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

    // spectra-scenario: shadow-dual-write / Before the import completes
    /// 驗證還沒開始重做時只寫主要來源，並留下兩邊可能不同的紀錄
    @Test
    func write_只寫主要來源_不重做並記錄缺口() async {
        // Given
        let coordinator = LedgerWriteCoordinator(stateStore: stateStore)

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
    func write_開始寫主要來源時_序號已經存檔() async {
        // Given
        let coordinator = LedgerWriteCoordinator(stateStore: stateStore)
        _ = await coordinator.startIfTrusted()

        // When
        let sequences = await coordinator.write(
            primary: { [directory] in
                MigrationStateStoreTestSupport.makeStore(in: directory).sequences
            },
            secondary: { _ in .same },
            onUnknownOutcome: {}
        )
        await coordinator.waitUntilIdle()

        // Then
        #expect(sequences == MigrationSequences(writeIntent: 6, secondaryApplied: 5))
    }

    // spectra-scenario: shadow-dual-write / The SwiftData write fails
    // spectra-scenario: shadow-dual-write / The SwiftData write fails before a termination
    /// 驗證主要來源失敗時交回原本的錯誤、不重做，也不留下疑點
    ///
    /// - Parameter startsMirroring: 是否已經開始重做
    @Test(arguments: [true, false])
    func write_主要來源失敗_不重做且沒有疑點(startsMirroring: Bool) async {
        // Given
        let coordinator = LedgerWriteCoordinator(stateStore: stateStore)
        if startsMirroring {
            _ = await coordinator.startIfTrusted()
        }

        // When
        let error = await #expect(throws: PrimaryFailure.self) {
            try await coordinator.write(
                primary: { () async throws(PrimaryFailure) -> Void in
                    throw PrimaryFailure(code: 7)
                },
                secondary: { [log] _ in
                    log.append("重做")
                    return .same
                },
                onUnknownOutcome: {}
            )
        }
        await coordinator.waitUntilIdle()

        // Then
        #expect(error == PrimaryFailure(code: 7))
        #expect(log.events == [])
        #expect(coordinator.suspicion == nil)
        #expect(stateStore.sequences == MigrationSequences(writeIntent: 6, secondaryApplied: 6))
    }

    /// 驗證主要來源失敗又不能確定有沒有寫入時，不重做、留下缺口並通知呼叫端
    ///
    /// - Parameter startsMirroring: 是否已經開始重做
    @Test(arguments: [true, false])
    func write_主要來源的結果不明_留下缺口並通知(startsMirroring: Bool) async {
        // Given
        let coordinator = LedgerWriteCoordinator(stateStore: stateStore)
        if startsMirroring {
            _ = await coordinator.startIfTrusted()
        }

        // When
        await #expect(throws: SharedLedgerError.interrupted) {
            try await coordinator.write(
                primary: { () async throws(SharedLedgerError) -> Void in
                    throw .interrupted
                },
                secondary: { [log] _ in
                    log.append("重做")
                    return .same
                },
                onUnknownOutcome: { [log] in
                    log.append("不明")
                }
            )
        }
        await coordinator.waitUntilIdle()

        // Then
        #expect(log.events == ["不明"])
        #expect(coordinator.suspicion == .lostWrites)
        #expect(stateStore.sequences == MigrationSequences(writeIntent: 6, secondaryApplied: 5))
    }

    /// 驗證主要來源失敗的一筆不會讓還沒重做的前一筆先被算成處理完
    @Test
    func write_前一筆還沒重做時失敗_已套用的序號不前進() async {
        // Given
        let coordinator = LedgerWriteCoordinator(stateStore: stateStore)
        _ = await coordinator.startIfTrusted()
        let mayRepeat = Signal()
        await write("1", through: coordinator, repeating: { await mayRepeat.wait() })

        // When
        await #expect(throws: PrimaryFailure.self) {
            try await coordinator.write(
                primary: { () async throws(PrimaryFailure) -> Void in
                    throw PrimaryFailure(code: 7)
                },
                secondary: { _ in .same },
                onUnknownOutcome: {}
            )
        }
        let sequencesBeforeRepeat = stateStore.sequences
        mayRepeat.send()
        await coordinator.waitUntilIdle()

        // Then
        #expect(sequencesBeforeRepeat == MigrationSequences(writeIntent: 7, secondaryApplied: 5))
        #expect(stateStore.sequences == MigrationSequences(writeIntent: 7, secondaryApplied: 7))
    }

    /// 驗證有疑點時不直接開始重做
    @Test
    func startIfTrusted_上次有寫入沒有重做_不開始() async throws {
        // Given
        try stateStore.recordWriteIntent(6)
        let coordinator = LedgerWriteCoordinator(stateStore: stateStore)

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
        let coordinator = LedgerWriteCoordinator(stateStore: stateStore)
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
        let coordinator = LedgerWriteCoordinator(stateStore: stateStore)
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
        let coordinator = LedgerWriteCoordinator(stateStore: stateStore)
        _ = await coordinator.startIfTrusted()

        // When
        await coordinator.write(primary: {}, secondary: { _ in outcome }, onUnknownOutcome: {})
        await coordinator.waitUntilIdle()

        // Then
        #expect(coordinator.suspicion == suspicion)
        #expect(stateStore.sequences == sequences)
    }

    // MARK: - 取快照

    // spectra-scenario: shadow-dual-write / A write that is still running when the import starts
    /// 驗證寫入還沒完成時要求快照，會等它完成才讀，並把它算在快照內
    @Test
    func takeSnapshot_有寫入還沒完成_等它完成才讀取() async {
        // Given
        let coordinator = LedgerWriteCoordinator(stateStore: stateStore)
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

    // spectra-scenario: shadow-dual-write / A write after the import snapshot
    /// 驗證取快照之後的寫入留到恢復才依序重做，結清後沒有疑點
    @Test
    func resume_取快照後有寫入_恢復後才依序重做() async {
        // Given
        let coordinator = LedgerWriteCoordinator(stateStore: stateStore)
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
        let coordinator = LedgerWriteCoordinator(stateStore: stateStore)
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
        let coordinator = LedgerWriteCoordinator(stateStore: stateStore)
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
        let coordinator = LedgerWriteCoordinator(stateStore: stateStore)
        _ = await coordinator.startIfTrusted()

        // When
        let error = await #expect(throws: PrimaryFailure.self) {
            try await coordinator.takeSnapshot { () async throws(PrimaryFailure) -> Void in
                throw PrimaryFailure(code: 9)
            }
        }
        await write("1", through: coordinator)
        await coordinator.waitUntilIdle()

        // Then
        #expect(error == PrimaryFailure(code: 9))
        #expect(coordinator.permission == .shadow)
        #expect(log.events == ["開始1", "完成1", "重做1"])
    }

    /// 驗證結清只到快照為止，之後才發生的不同仍然保留
    @Test
    func resume_快照之後才出現不同_疑點保留() async {
        // Given
        let coordinator = LedgerWriteCoordinator(stateStore: stateStore)
        _ = await coordinator.startIfTrusted()
        let firstSnapshot = await coordinator.takeSnapshot {}
        await coordinator.write(
            primary: {},
            secondary: { _ in
                .different(
                    ReturnedContentDifference(
                        legacyCode: "succeeded",
                        sharedCode: "saveFailed",
                        fieldNames: []
                    )
                )
            },
            onUnknownOutcome: {}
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
        let coordinator = LedgerWriteCoordinator(stateStore: stateStore)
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
    @Test(.timeLimit(.minutes(1)))
    func stop_重做中的寫入還沒結束_等它結束才返回() async {
        // Given
        let coordinator = LedgerWriteCoordinator(stateStore: stateStore)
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
        let stopping = Task.immediate { [log] in
            await coordinator.stop()
            log.append("已停止")
        }
        // 停止的工作執行之後許可才會改變，這時再寫入一定排在它後面；逾時取消時離開迴圈
        while coordinator.permission != .primaryOnly, !Task.isCancelled {
            await Task.yield()
        }
        await write("2", through: coordinator)
        repeatMayFinish.send()
        await stopping.value

        // Then
        #expect(log.events == ["開始1", "完成1", "開始2", "完成2", "重做1", "已停止"])
    }

    // MARK: - 終止之後

    // spectra-scenario: shadow-dual-write / The app is terminated before a shared write
    /// 驗證還沒重做就終止時，下次建立會看出有寫入沒有重做
    @Test
    func init_上次還沒重做就終止_視為有寫入沒有重做() async {
        // Given
        let coordinator = LedgerWriteCoordinator(stateStore: stateStore)
        _ = await coordinator.startIfTrusted()
        _ = await coordinator.takeSnapshot {}
        await write("1", through: coordinator)

        // When
        let relaunched = LedgerWriteCoordinator(
            stateStore: MigrationStateStoreTestSupport.makeStore(in: directory)
        )

        // Then
        #expect(relaunched.suspicion == .lostWrites)
    }

    // spectra-scenario: shadow-dual-write / A lost write is followed by an applied write
    /// 驗證遺失一筆之後，後面的寫入套用成功也不會蓋掉遺失的紀錄
    @Test
    func resume_遺失一筆後又套用一筆_再次啟動仍看得出遺失() async throws {
        // Given
        try stateStore.recordWriteIntent(6)
        let coordinator = LedgerWriteCoordinator(stateStore: stateStore)
        _ = await coordinator.takeSnapshot {}
        await write("1", through: coordinator)
        _ = await coordinator.takeSnapshot {}

        // When
        let relaunched = LedgerWriteCoordinator(
            stateStore: MigrationStateStoreTestSupport.makeStore(in: directory)
        )

        // Then
        #expect(log.events == ["開始1", "完成1", "重做1"])
        #expect(relaunched.suspicion == .lostWrites)
    }
}

// MARK: - Nested Types

private extension LedgerWriteCoordinatorTests {

    /// 主要來源的失敗
    struct PrimaryFailure: Error, Equatable {

        /// 用來分辨是不是同一個錯誤
        let code: Int
    }
}

// MARK: - Private Method

private extension LedgerWriteCoordinatorTests {

    /// 經過協調者寫入一筆，兩邊各記下開始、完成與重做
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
        await coordinator.write(
            primary: { [log] in
                log.append("開始\(name)")
                await primary()
                log.append("完成\(name)")
            },
            secondary: { [log] _ in
                await secondary()
                log.append("重做\(name)")
                return .same
            },
            onUnknownOutcome: {}
        )
    }
}
