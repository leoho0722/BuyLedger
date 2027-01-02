//
//  LaunchTestBench.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2027/1/2.
//

import BuyLedgerSharedData
import Foundation

@testable import BuyLedger

/// 以暫存目錄與帳本的替身執行啟動準備；每次呼叫 `launch()` 就是再啟動一次
struct LaunchTestBench {

    // MARK: - Properties

    /// 啟動準備使用的檔案在暫存目錄的位置
    let locations: LaunchFileLocations

    /// 帳本的替身
    let ledger: KotlinReference<MockLaunchLedger>

    /// 啟動紀錄是否寫得進去
    let canWriteRecord = LockedValue(true)

    /// 刪除時失敗的檔案或目錄名稱
    let undeletableNames = LockedValue<Set<String>>([])

    /// 記下的失敗與警告
    let log = EventLog()

    // MARK: - Init

    /// 建立暫存目錄
    ///
    /// - Parameter ledger: 帳本的替身
    /// - Throws: 目錄建立失敗時丟出錯誤
    init(ledger: MockLaunchLedger = MockLaunchLedger()) throws {
        locations = LaunchFileLocations(
            rootDirectory: .temporaryDirectory.appending(path: "launch-\(UUID().uuidString)")
        )
        self.ledger = KotlinReference(ledger)
        try FileManager.default.createDirectory(
            at: locations.rootDirectory,
            withIntermediateDirectories: true
        )
    }
}

// MARK: - Internal Method

extension LaunchTestBench {

    /// 以目前的檔案啟動一次，還沒有開始準備
    ///
    /// - Parameter waitUntilReady: 等到可以開始開啟帳本，預設立刻開始
    /// - Returns: 這次啟動的啟動準備與收到的結果
    func launch(
        waitUntilReady: @escaping LedgerLaunchPreparer.WaitUntilReady = {}
    ) -> Launch {
        Launch(procedure: makeProcedure(), waitUntilReady: waitUntilReady)
    }

    /// 以目前的檔案建立開啟帳本的步驟
    ///
    /// - Returns: 每次都重新讀取啟動紀錄的步驟
    func makeProcedure() -> LedgerLaunchProcedure {
        makeProcedure(ledger: ledger)
    }

    /// 啟動一次，帳本停在指定的步驟時 App 就結束
    ///
    /// - Parameters:
    ///   - call: 停住的步驟
    ///   - openResult: 開啟帳本的結果
    /// - Returns: 一次中途結束的啟動；取消它代表 App 結束
    func launchStopping(
        at call: String,
        openResult: MockLaunchLedger.Result = .usable
    ) -> StoppedLaunch {
        let hasReached = Signal()
        let ledger = MockLaunchLedger(openResult: openResult) { name in
            guard name == call else {
                return
            }
            hasReached.send()
            try await Signal().sleepUntilCancelled()
        }
        return StoppedLaunch(
            launch: Launch(procedure: makeProcedure(ledger: KotlinReference(ledger))),
            hasReached: hasReached
        )
    }

    /// 在根目錄建立一個檔案
    ///
    /// - Parameter name: 檔案名稱
    /// - Throws: 寫入失敗時丟出錯誤
    func addFile(_ name: String) throws {
        try Data(name.utf8).write(to: locations.rootDirectory.appending(path: name))
    }

    /// 在根目錄建立一個有內容的目錄
    ///
    /// - Parameter name: 目錄名稱
    /// - Throws: 建立失敗時丟出錯誤
    func addDirectory(_ name: String) throws {
        let directory = locations.rootDirectory.appending(path: name)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data(name.utf8).write(to: directory.appending(path: "content"))
    }

    /// 根目錄第一層的名稱
    ///
    /// - Returns: 依名稱排序的項目
    /// - Throws: 列不出目錄的內容時丟出錯誤
    func itemNames() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: locations.rootDirectory.path).sorted()
    }

    /// 從檔案讀出啟動紀錄
    ///
    /// - Returns: 檔案的內容
    /// - Throws: 讀不到或讀不懂時丟出錯誤
    func readRecord() throws -> LaunchRecord {
        try JSONDecoder().decode(
            LaunchRecord.self,
            from: Data(contentsOf: locations.recordFile)
        )
    }

    /// 直接寫入啟動紀錄，當成之前的啟動留下的
    ///
    /// - Parameter record: 紀錄的內容
    /// - Throws: 寫入失敗時丟出錯誤
    func writeRecord(_ record: LaunchRecord) throws {
        try JSONEncoder().encode(record).write(to: locations.recordFile)
    }

    /// 刪除暫存目錄
    ///
    /// - Throws: 刪除失敗時丟出錯誤
    func remove() throws {
        try FileManager.default.removeItem(at: locations.rootDirectory)
    }
}

// MARK: - Nested Types

extension LaunchTestBench {

    /// 停在某個步驟就結束的一次啟動
    struct StoppedLaunch {

        /// 這次啟動
        let launch: Launch

        /// 已經停在指定的步驟
        let hasReached: Signal

        /// 開始準備，停在指定的步驟時結束
        func run() async {
            let preparation = Task {
                try await launch.preparer.object.prepare(emitter: launch.emitter.object)
            }
            await hasReached.wait()
            preparation.cancel()
            _ = await preparation.result
        }
    }

    /// App 的一次啟動
    struct Launch {

        /// 這次啟動的啟動準備
        let preparer: KotlinReference<LedgerLaunchPreparer>

        /// 記下結果的接收端
        let emitter = KotlinReference(RecordingLaunchReadinessEmitter())

        /// 建立一次啟動
        ///
        /// - Parameters:
        ///   - procedure: 開啟帳本的步驟
        ///   - waitUntilReady: 等到可以開始開啟帳本，預設立刻開始
        init(
            procedure: LedgerLaunchProcedure,
            waitUntilReady: @escaping LedgerLaunchPreparer.WaitUntilReady = {}
        ) {
            // 清理在送出結果之後直接執行，測試才不必等背景工作
            preparer = KotlinReference(
                LedgerLaunchPreparer(
                    procedure: procedure,
                    waitUntilReady: waitUntilReady,
                    startCleanup: { $0() }
                )
            )
        }

        /// 開始準備，等到帳本可以使用或需要使用者決定
        ///
        /// - Returns: 準備的結果；帳本不能使用時，準備仍在等待使用者的處置
        func prepare() async -> RecordingLaunchReadinessEmitter.Record? {
            Task { [preparer, emitter] in
                // 只有被取消時才丟出錯誤，這時沒有人在等結果
                try? await preparer.object.prepare(emitter: emitter.object)
            }
            for await record in emitter.object.arrivals {
                if case .preparing = record {
                    continue
                }
                return record
            }
            return nil
        }

        /// 執行使用者選的處置，說明是目前畫面上的那一則
        ///
        /// - Parameter code: 處置代碼
        /// - Returns: 做完之後的結果
        /// - Throws: 被取消時丟出錯誤
        func resolve(_ code: String) async throws -> RecordingLaunchReadinessEmitter.Record {
            let current = RecordingLaunchReadinessEmitter.Record(preparer.object.currentReadiness())
            try await preparer.object.resolve(
                resolutionCode: code,
                explanation: current.prompt?.explanation ?? ""
            )
            return RecordingLaunchReadinessEmitter.Record(preparer.object.currentReadiness())
        }
    }
}

// MARK: - Private Method

private extension LaunchTestBench {

    /// 以暫存目錄與替身建立開啟帳本的步驟
    ///
    /// - Parameter ledger: 帳本的替身
    /// - Returns: 每次都重新讀取啟動紀錄的步驟
    func makeProcedure(ledger: KotlinReference<MockLaunchLedger>) -> LedgerLaunchProcedure {
        LedgerLaunchProcedure(
            ledger: KotlinReference(ledger.object),
            recordStore: LaunchRecordStore(
                fileURL: locations.recordFile,
                writeFile: { [canWriteRecord] data, url in
                    guard canWriteRecord.value else {
                        throw CocoaError(.fileWriteOutOfSpace)
                    }
                    try data.write(to: url, options: .atomic)
                },
                logWarning: { [log] in log.append($0) }
            ),
            legacyFiles: LegacyStoreFiles(
                rootDirectory: locations.rootDirectory,
                removeItem: { [undeletableNames] url in
                    guard !undeletableNames.value.contains(url.lastPathComponent) else {
                        throw CocoaError(.fileWriteNoPermission)
                    }
                    try FileManager.default.removeItem(at: url)
                },
                logWarning: { [log] in log.append($0) }
            ),
            movedAsideDirectory: locations.movedAsideDirectory,
            now: { TestEnvironment().fixedNow },
            reportFailure: { [log] in log.append($0) }
        )
    }
}
