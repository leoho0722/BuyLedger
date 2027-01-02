//
//  LedgerLaunchPreparerTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2027/1/2.
//

import BuyLedgerSharedData
import Foundation
import Testing

@testable import BuyLedger

/// `LedgerLaunchPreparer` 開啟帳本的單元測試，以帳本的替身驗證順序、結果與啟動紀錄
///
/// - Note: 等待的結果一直沒有送出時不會停止等待，以時間上限讓測試失敗
@Suite(.timeLimit(.hangLimit))
struct LedgerLaunchPreparerTests {

    /// 驗證開始準備之前是還在判斷，建立時不碰帳本
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("開始準備之前還在判斷")
    func currentReadiness_還沒開始_還在判斷() throws {
        // Given
        let bench = try LaunchTestBench()

        // When
        let readiness = bench.launch().preparer.object.currentReadiness()

        // Then
        #expect(
            RecordingLaunchReadinessEmitter.Record(readiness) == .preparing(isUpdatingData: false)
        )
        #expect(bench.ledger.object.calls.isEmpty)
        try bench.remove()
    }

    /// 驗證檢查通過並清理照片之後才回報可以使用，回報之前已經記下開啟過帳本
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("檢查並清理照片後才可以使用")
    func prepare_帳本完好_清理照片後可以使用() async throws {
        // Given
        let bench = try LaunchTestBench()
        let launch = bench.launch()

        // When
        try await launch.preparer.object.prepare(emitter: launch.emitter.object)

        // Then
        #expect(
            launch.emitter.object.records == [
                .preparing(isUpdatingData: false),
                .dataAvailable(legacyData: .absent),
            ]
        )
        #expect(bench.ledger.object.calls == ["openAndCheck", "cleanUpPhotos"])
        #expect(try bench.readRecord().hasOpenedLedger)
        #expect(bench.log.events.isEmpty)
        try bench.remove()
    }

    // spectra-scenario: persistence-failure-recovery / The first launch after an installation
    /// 驗證沒有帳本、舊檔案與紀錄時建立空的帳本
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("第一次安裝時建立空的帳本")
    func prepare_第一次安裝_建立空的帳本() async throws {
        // Given
        let bench = try LaunchTestBench(ledger: MockLaunchLedger(openResult: .missing))

        // When
        let result = await bench.launch().prepare()

        // Then
        #expect(result == .dataAvailable(legacyData: .absent))
        #expect(bench.ledger.object.calls == ["openAndCheck", "create"])
        #expect(try bench.readRecord().hasOpenedLedger)
        try bench.remove()
    }

    // spectra-scenario: persistence-failure-recovery / The ledger is missing on a device that was used before
    /// 驗證還有舊版的檔案而沒有帳本時說明遺失，不建立帳本也不刪除檔案
    ///
    /// - Parameter name: 舊版留下的檔案
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test(
        "有舊檔案而沒有帳本時說明遺失",
        arguments: ["BuyLedger.store", "BuyLedger-migration-state.json"]
    )
    func prepare_有舊檔案而沒有帳本_說明遺失(name: String) async throws {
        // Given
        let bench = try LaunchTestBench(ledger: MockLaunchLedger(openResult: .missing))
        try bench.addFile(name)

        // When
        let result = await bench.launch().prepare()

        // Then
        let prompt = try #require(result?.prompt)
        #expect(
            prompt == Prompt(
                options: [
                    Option(code: "startEmpty", needsConfirmation: true, needsUnlock: true),
                ],
                explanation: "MISSING@false"
            )
        )
        #expect(bench.ledger.object.calls == ["openAndCheck"])
        #expect(try bench.itemNames().contains(name))
        try bench.remove()
    }

    // spectra-scenario: persistence-failure-recovery / The ledger disappears after the earlier files were deleted
    /// 驗證舊檔案刪除之後，改由啟動紀錄看出帳本不見了
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("開啟過的帳本不見時說明遺失")
    func prepare_開啟過的帳本不見_說明遺失() async throws {
        // Given
        let bench = try LaunchTestBench()
        _ = await bench.launch().prepare()
        bench.ledger.object.setOpenResult(.missing)

        // When
        let result = await bench.launch().prepare()

        // Then
        #expect(result?.prompt?.explanation == "MISSING@false")
        #expect(!bench.ledger.object.calls.contains("create"))
        try bench.remove()
    }

    // spectra-scenario: persistence-failure-recovery / The launch record cannot be read and the ledger is missing
    /// 驗證啟動紀錄讀不懂而沒有帳本時，兩次啟動都說明遺失
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("紀錄讀不懂而沒有帳本時，每次都說明遺失")
    func prepare_紀錄讀不懂而沒有帳本_兩次都說明遺失() async throws {
        // Given
        let bench = try LaunchTestBench(ledger: MockLaunchLedger(openResult: .missing))
        try Data("not json".utf8).write(to: bench.locations.recordFile)

        // When
        let first = await bench.launch().prepare()
        let second = await bench.launch().prepare()

        // Then
        #expect(first?.prompt?.explanation == "MISSING@false")
        #expect(second?.prompt?.explanation == "MISSING@false")
        #expect(bench.ledger.object.calls == ["openAndCheck", "openAndCheck"])
        try bench.remove()
    }

    // spectra-scenario: persistence-failure-recovery / A failure in a release build of the iOS app
    /// 驗證每一種開啟失敗都交出原因與可以選的處置，只做檢查，並記下原因與錯誤的型別
    ///
    /// - Parameter example: 不能使用的原因與可以選的處置
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("不能使用時交出原因與處置，不做其他事", arguments: FailureExample.all)
    func prepare_帳本不能使用_交出原因與處置(example: FailureExample) async throws {
        // Given
        let bench = try LaunchTestBench(
            ledger: MockLaunchLedger(
                openResult: .failed(reasonName: example.reasonName, errorType: "SQLiteException")
            )
        )

        // When
        let result = await bench.launch().prepare()

        // Then
        let prompt = try #require(result?.prompt)
        #expect(
            prompt == Prompt(options: example.options, explanation: "\(example.reasonName)@false")
        )
        #expect(bench.ledger.object.calls == ["openAndCheck"])
        #expect(bench.log.events == ["帳本不能使用：\(example.reasonName)，SQLiteException"])
        try bench.remove()
    }

    /// 驗證建立不出帳本時可以再試，空間足夠之後開始使用
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("建立不出帳本時再試一次後可以使用")
    func resolve_建立不出帳本後再試_可以使用() async throws {
        // Given
        let bench = try LaunchTestBench(
            ledger: MockLaunchLedger(
                openResult: .missing,
                createResult: .failed(reasonName: "NOT_CREATED")
            )
        )
        let launch = bench.launch()
        let blocked = await launch.prepare()

        // When
        let failedAgain = try await launch.resolve("retry")
        bench.ledger.object.setCreateResult(.usable)
        let retried = try await launch.resolve("retry")

        // Then
        #expect(blocked?.prompt?.explanation == "NOT_CREATED@false")
        #expect(blocked?.prompt?.hasFailedResolution == false)
        #expect(failedAgain.prompt?.hasFailedResolution == true)
        #expect(retried == .dataAvailable(legacyData: .absent))
        try bench.remove()
    }

    // spectra-scenario: persistence-failure-recovery / Retrying after the cause is gone
    /// 驗證再試一次時先回報準備中再送出結果，原因不同時不標記為沒有做完
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("再試一次時依序送出準備中與新的結果")
    func resolve_再試一次_依序送出結果() async throws {
        // Given
        let bench = try LaunchTestBench(
            ledger: MockLaunchLedger(openResult: .failed(reasonName: "NOT_UPGRADED"))
        )
        let launch = bench.launch()
        _ = await launch.prepare()

        // When
        bench.ledger.object.setOpenResult(.failed(reasonName: "DAMAGED"))
        let damaged = try await launch.resolve("retry")
        bench.ledger.object.setOpenResult(.usable)
        _ = try await launch.resolve("retry")

        // Then
        #expect(damaged.prompt?.explanation == "DAMAGED@false")
        #expect(damaged.prompt?.hasFailedResolution == false)
        #expect(
            launch.emitter.object.records.suffix(4) == [
                .preparing(isUpdatingData: true),
                damaged,
                .preparing(isUpdatingData: true),
                .dataAvailable(legacyData: .absent),
            ]
        )
        try bench.remove()
    }

    /// 驗證原因已經改變、沒有提供或讀不懂的處置都不執行，結果不變
    ///
    /// - Parameter request: 處置代碼與使用者做選擇時的說明
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test(
        "原因不同或沒有這個處置時不執行",
        arguments: [
            ("retry", "DAMAGED@false"),
            ("retry", "unknown"),
            ("moveAside", "NOT_UPGRADED@false"),
            ("unknown", "NOT_UPGRADED@false"),
        ]
    )
    func resolve_原因不同或沒有這個處置_不執行(request: (String, String)) async throws {
        // Given
        let bench = try LaunchTestBench(
            ledger: MockLaunchLedger(openResult: .failed(reasonName: "NOT_UPGRADED"))
        )
        let launch = bench.launch()
        let blocked = await launch.prepare()

        // When
        try await launch.preparer.object.resolve(
            resolutionCode: request.0,
            explanation: request.1
        )

        // Then
        #expect(bench.ledger.object.calls == ["openAndCheck"])
        #expect(launch.emitter.object.records.last == blocked)
        #expect(launch.emitter.object.records.count == 2)
        try bench.remove()
    }

    /// 驗證等待使用者決定時被取消會丟出取消錯誤，之後的結果只記下來，不再送給接收端
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("取消後丟出取消錯誤，不再送出結果")
    func prepare_取消_丟出取消錯誤且不再送出() async throws {
        // Given
        let bench = try LaunchTestBench(
            ledger: MockLaunchLedger(openResult: .failed(reasonName: "UNREADABLE"))
        )
        let launch = bench.launch()
        var arrivals = launch.emitter.object.arrivals.makeAsyncIterator()
        let observation = Task {
            try await launch.preparer.object.prepare(emitter: launch.emitter.object)
        }
        _ = await arrivals.next()
        _ = await arrivals.next()

        // When
        observation.cancel()

        // Then
        await #expect(throws: CancellationError.self) { try await observation.value }
        bench.ledger.object.setOpenResult(.usable)
        #expect(try await launch.resolve("retry") == .dataAvailable(legacyData: .absent))
        #expect(launch.emitter.object.records.count == 2)
        try bench.remove()
    }

    /// 驗證還不能開始之前只回報還在判斷，不開啟帳本，可以開始之後才開啟
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("可以開始之前不開啟帳本")
    func prepare_還不能開始_等到可以開始才開啟() async throws {
        // Given
        let bench = try LaunchTestBench()
        let isWaiting = Signal()
        let canStart = Signal()
        let launch = bench.launch {
            isWaiting.send()
            await canStart.wait()
        }

        // When
        async let result = launch.prepare()
        await isWaiting.wait()
        let callsBeforeStart = bench.ledger.object.calls
        canStart.send()

        // Then
        #expect(await result == .dataAvailable(legacyData: .absent))
        #expect(callsBeforeStart.isEmpty)
        #expect(bench.ledger.object.calls == ["openAndCheck", "cleanUpPhotos"])
        try bench.remove()
    }

    /// 驗證可以開始之前就取消時，之後也不開啟帳本
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("可以開始之前取消時不開啟帳本")
    func prepare_可以開始之前取消_不開啟帳本() async throws {
        // Given
        let bench = try LaunchTestBench()
        let isWaiting = Signal()
        let canStart = Signal()
        let launch = bench.launch {
            isWaiting.send()
            await canStart.wait()
        }
        let preparation = Task {
            try await launch.preparer.object.prepare(emitter: launch.emitter.object)
        }
        await isWaiting.wait()

        // When
        preparation.cancel()
        canStart.send()

        // Then
        await #expect(throws: CancellationError.self) { try await preparation.value }
        #expect(bench.ledger.object.calls.isEmpty)
        try bench.remove()
    }

    /// 驗證開啟帳本期間會等到結束，結束之後與開始之前都立刻返回
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("開啟帳本期間等到結束才返回")
    func waitUntilIdle_開啟期間_等到結束() async throws {
        // Given
        let isOpening = Signal()
        let canFinish = Signal()
        let bench = try LaunchTestBench(
            ledger: MockLaunchLedger { name in
                guard name == "openAndCheck" else {
                    return
                }
                isOpening.send()
                await canFinish.wait()
            }
        )
        let launch = bench.launch()
        let events = EventLog()
        await launch.preparer.object.waitUntilIdle()

        // When
        async let result = launch.prepare()
        await isOpening.wait()
        let waiting = Task {
            await launch.preparer.object.waitUntilIdle()
            events.append("已結束")
        }
        for _ in 0..<20 {
            await Task.yield()
        }
        let eventsWhileOpening = events.events
        canFinish.send()
        await waiting.value

        // Then
        #expect(await result == .dataAvailable(legacyData: .absent))
        #expect(eventsWhileOpening.isEmpty)
        #expect(events.events == ["已結束"])
        await launch.preparer.object.waitUntilIdle()
        try bench.remove()
    }

    /// 驗證開啟途中取消準備時，正在等待的呼叫端也會繼續
    ///
    /// - Throws: 存取檔案失敗時丟出錯誤
    @Test("取消準備時放行等待的呼叫端")
    func waitUntilIdle_取消準備_放行等待的呼叫端() async throws {
        // Given
        let bench = try LaunchTestBench()
        let stopped = bench.launchStopping(at: "openAndCheck")
        let running = Task { await stopped.run() }
        await stopped.hasReached.wait()

        // When
        await stopped.launch.preparer.object.waitUntilIdle()

        // Then
        await running.value
        #expect(stopped.launch.emitter.object.records == [.preparing(isUpdatingData: false)])
        try bench.remove()
    }
}

// MARK: - Nested Types

extension LedgerLaunchPreparerTests {

    /// 處置畫面的內容
    typealias Prompt = RecordingLaunchReadinessEmitter.Prompt

    /// 處置畫面的一個選項
    typealias Option = RecordingLaunchReadinessEmitter.Option

    /// 帳本打不開的一種原因與可以選的處置
    struct FailureExample: Sendable {

        /// 每一種開啟失敗的原因
        static let all = [
            FailureExample(reasonName: "NOT_UPGRADED", options: [Option(code: "retry")]),
            FailureExample(reasonName: "UNREADABLE", options: retryAndMove),
            FailureExample(reasonName: "DAMAGED", options: retryAndMove),
            FailureExample(reasonName: "NEWER_SCHEMA", options: [moveAside]),
        ]

        /// 先列出再試一次，再列出移開
        private static let retryAndMove = [Option(code: "retry"), moveAside]

        /// 確認並解鎖後移開
        private static let moveAside = Option(
            code: "moveAside",
            needsConfirmation: true,
            needsUnlock: true
        )

        /// 原因的名稱
        let reasonName: String

        /// 可以選的處置
        let options: [Option]
    }
}
