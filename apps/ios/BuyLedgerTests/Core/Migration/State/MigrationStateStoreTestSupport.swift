//
//  MigrationStateStoreTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation
import Synchronization
import Testing

@testable import BuyLedger

/// `MigrationStateStore` 測試共用的暫存目錄、檔案讀寫與固定內容
enum MigrationStateStoreTestSupport {

    // MARK: - Properties

    /// 由版號 100 寫入、以 SwiftData 為主的狀態檔
    static let swiftDataStateJSON = """
        {"schemaVersion": 1, "primaryStore": "swiftData", "writerBuild": "100",
        "everSharedPrimary": false}
        """

    /// 由版號 100 寫入、在 1000 切換到共用資料庫的狀態檔
    static let sharedStateJSON = """
        {"schemaVersion": 1, "primaryStore": "shared", "writerBuild": "100",
        "everSharedPrimary": true, "switchedAt": 1000}
        """
}

// MARK: - Nested Types

extension MigrationStateStoreTestSupport {

    /// 模擬寫檔失敗
    struct WriteFailure: Error {}

    /// 記下切換時存不進儲存裝置，接著也不能還原的進度
    private enum SwitchRecordFailure {

        /// 還沒記下切換
        case pending

        /// 已經寫檔，還沒確實存到儲存裝置
        case written

        /// 沒有存到儲存裝置，等著還原
        case notSynchronized

        /// 還原也失敗，之後恢復正常
        case finished
    }
}

// MARK: - Internal Method

extension MigrationStateStoreTestSupport {

    /// 建立一個空的暫存目錄
    ///
    /// - Returns: 暫存目錄的位置
    /// - Throws: 目錄建立失敗時丟出底層檔案錯誤
    static func makeDirectory() throws -> URL {
        let directory = URL.temporaryDirectory
            .appending(path: "MigrationState-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        return directory
    }

    /// 刪除測試建立的暫存目錄
    ///
    /// - Parameter directory: 要刪除的目錄
    static func removeDirectory(_ directory: URL) {
        do {
            try FileManager.default.removeItem(at: directory)
        } catch {
            Issue.record("無法清除測試暫存目錄：\(error.localizedDescription)")
        }
    }

    /// 以指定目錄建立版號 200 的儲存
    ///
    /// - Parameter directory: 放狀態檔與序號檔的目錄
    /// - Returns: 讀取過該目錄的儲存
    static func makeStore(in directory: URL) -> MigrationStateStore {
        MigrationStateStore(directory: directory, writerBuild: "200")
    }

    /// 建立每次寫檔都失敗的儲存
    ///
    /// - Parameter directory: 放狀態檔與序號檔的目錄
    /// - Returns: 讀取過該目錄的儲存
    static func makeStoreWithFailingWriter(in directory: URL) -> MigrationStateStore {
        MigrationStateStore(directory: directory, writerBuild: "200") { _, _ in
            throw WriteFailure()
        }
    }

    /// 建立狀態檔可以改成寫不進去、序號檔照常寫入的儲存；換上新的狀態檔之前先寫的內容也寫不進去
    ///
    /// - Parameters:
    ///   - directory: 放狀態檔與序號檔的目錄
    ///   - writerBuild: 目前 App 的組建版號
    ///   - isFailing: 狀態檔現在是否寫不進去
    /// - Returns: 讀取過該目錄的儲存
    static func makeStoreFailingStateWrite(
        in directory: URL,
        writerBuild: String,
        isFailing: @escaping @Sendable () -> Bool
    ) -> MigrationStateStore {
        let sequenceFileURL = Self.sequenceFileURL(in: directory)
        return MigrationStateStore(
            directory: directory,
            writerBuild: writerBuild,
            writeFile: { data, url in
                guard url == sequenceFileURL || !isFailing() else {
                    throw WriteFailure()
                }
                try data.write(to: url, options: .atomic)
            }
        )
    }

    /// 建立序號檔寫不進去、狀態檔照常寫入的儲存
    ///
    /// - Parameters:
    ///   - directory: 放狀態檔與序號檔的目錄
    ///   - writerBuild: 目前 App 的組建版號
    /// - Returns: 讀取過該目錄的儲存
    static func makeStoreFailingSequenceWrite(
        in directory: URL,
        writerBuild: String
    ) -> MigrationStateStore {
        let sequenceFileURL = Self.sequenceFileURL(in: directory)
        return MigrationStateStore(
            directory: directory,
            writerBuild: writerBuild,
            writeFile: { data, url in
                guard url != sequenceFileURL else {
                    throw WriteFailure()
                }
                try data.write(to: url, options: .atomic)
            }
        )
    }

    /// 建立指定的檔案或資料夾沒辦法存到儲存裝置、其他動作照常的儲存
    ///
    /// - Parameters:
    ///   - directory: 放狀態檔與序號檔的目錄
    ///   - writerBuild: 目前 App 的組建版號
    ///   - isFailing: 收到檔案或資料夾的位置，存不進去時為 `true`
    /// - Returns: 讀取過該目錄的儲存
    static func makeStoreFailingSynchronization(
        in directory: URL,
        writerBuild: String,
        isFailing: @escaping @Sendable (URL) -> Bool
    ) -> MigrationStateStore {
        MigrationStateStore(
            directory: directory,
            writerBuild: writerBuild,
            synchronize: { url in
                guard !isFailing(url) else {
                    throw WriteFailure()
                }
                try url.synchronizeToStorage()
            }
        )
    }

    /// 建立寫檔成功、但沒辦法確實存到儲存裝置的儲存
    ///
    /// - Parameter directory: 放狀態檔與序號檔的目錄
    /// - Returns: 讀取過該目錄的儲存
    static func makeStoreWithFailingSynchronization(in directory: URL) -> MigrationStateStore {
        MigrationStateStore(
            directory: directory,
            writerBuild: "200",
            synchronize: { _ in
                throw WriteFailure()
            }
        )
    }

    /// 建立寫檔後沒辦法存到儲存裝置，而且最多只能寫指定次數的儲存
    ///
    /// - Parameters:
    ///   - directory: 放狀態檔與序號檔的目錄
    ///   - writeLimit: 可以寫檔的次數，之後都失敗
    /// - Returns: 讀取過該目錄的儲存
    static func makeStoreWithFailingRestoration(
        in directory: URL,
        writeLimit: Int
    ) -> MigrationStateStore {
        let writeCount = Mutex(0)
        return MigrationStateStore(
            directory: directory,
            writerBuild: "200",
            writeFile: { data, url in
                let isAllowed = writeCount.withLock { count in
                    count += 1
                    return count <= writeLimit
                }
                guard isAllowed else {
                    throw WriteFailure()
                }
                try data.write(to: url, options: .atomic)
            },
            synchronize: { _ in
                throw WriteFailure()
            }
        )
    }

    /// 建立記下切換時存不進儲存裝置、也不能還原的儲存，之後的寫檔恢復正常
    ///
    /// - Parameters:
    ///   - directory: 放狀態檔與序號檔的目錄
    ///   - writerBuild: 目前 App 的組建版號
    ///   - isWritten: 失敗之後檔案是否已經是新的內容
    /// - Returns: 讀取過該目錄的儲存
    static func makeStoreLosingSwitchRecord(
        in directory: URL,
        writerBuild: String,
        isWritten: Bool
    ) -> MigrationStateStore {
        let failure = Mutex(SwitchRecordFailure.pending)
        let stateFileURL = Self.stateFileURL(in: directory)
        return MigrationStateStore(
            directory: directory,
            writerBuild: writerBuild,
            writeFile: { data, url in
                let isSwitchRecord = url == stateFileURL
                    && String(decoding: data, as: UTF8.self).contains(#""primaryStore":"shared""#)
                let isSkipped = try failure.withLock { failure -> Bool in
                    switch failure {
                    case .pending where isSwitchRecord:
                        failure = .written
                        return !isWritten

                    case .notSynchronized where url == stateFileURL:
                        failure = .finished
                        throw WriteFailure()

                    case .pending, .written, .notSynchronized, .finished:
                        return false
                    }
                }
                if !isSkipped {
                    try data.write(to: url, options: .atomic)
                }
            },
            synchronize: { _ in
                try failure.withLock { failure in
                    guard failure == .written else {
                        return
                    }
                    failure = .notSynchronized
                    throw WriteFailure()
                }
            }
        )
    }

    /// 建立輪到要終止的動作時，只記得下一次啟動次數、之後什麼都寫不進去的儲存；
    /// 留在檔案裡的內容和記下次數後立刻終止相同
    ///
    /// - Parameters:
    ///   - directory: 放狀態檔與序號檔的目錄
    ///   - writerBuild: 目前 App 的組建版號
    ///   - isTerminating: 是否已經輪到要終止的動作
    /// - Returns: 讀取過該目錄的儲存
    static func makeStoreTerminatedAfterSequenceWrite(
        in directory: URL,
        writerBuild: String,
        isTerminating: @escaping @Sendable () -> Bool
    ) -> MigrationStateStore {
        let isTerminated = Mutex(false)
        let sequenceFileURL = Self.sequenceFileURL(in: directory)
        return MigrationStateStore(
            directory: directory,
            writerBuild: writerBuild,
            writeFile: { data, url in
                guard !isTerminated.withLock({ $0 }) else {
                    throw WriteFailure()
                }
                try data.write(to: url, options: .atomic)
                if isTerminating(), url == sequenceFileURL {
                    isTerminated.withLock { $0 = true }
                }
            },
            removeFile: { url in
                guard !isTerminated.withLock({ $0 }) else {
                    throw WriteFailure()
                }
                try FileManager.default.removeItem(at: url)
            }
        )
    }

    /// 建立清除寫回的序號時失敗、其他寫檔照常的儲存；留在檔案裡的內容和清除之前就終止相同
    ///
    /// - Parameters:
    ///   - directory: 放狀態檔與序號檔的目錄
    ///   - writerBuild: 目前 App 的組建版號
    /// - Returns: 讀取過該目錄的儲存
    static func makeStoreKeepingWriteBackRecord(
        in directory: URL,
        writerBuild: String
    ) -> MigrationStateStore {
        let sequenceFileURL = Self.sequenceFileURL(in: directory)
        return MigrationStateStore(
            directory: directory,
            writerBuild: writerBuild,
            writeFile: { data, url in
                if url == sequenceFileURL {
                    let sequences = try JSONDecoder().decode(MigrationSequences.self, from: data)
                    guard sequences.hasWriteBackRecord else {
                        throw WriteFailure()
                    }
                }
                try data.write(to: url, options: .atomic)
            },
            removeFile: { _ in
                throw WriteFailure()
            }
        )
    }

    /// 讓狀態檔存在但讀不到：在它的位置建立同名的目錄
    ///
    /// - Parameter directory: 放狀態檔的目錄
    /// - Throws: 目錄建立失敗時丟出底層檔案錯誤
    static func makeStateFileUnreadable(in directory: URL) throws {
        try FileManager.default.createDirectory(
            at: stateFileURL(in: directory),
            withIntermediateDirectories: false
        )
    }

    /// 改變檔案或目錄的存取權限
    ///
    /// - Parameters:
    ///   - permissions: POSIX 權限
    ///   - url: 檔案或目錄的位置
    /// - Throws: 權限無法修改時丟出底層檔案錯誤
    static func setPermissions(_ permissions: Int, at url: URL) throws {
        try FileManager.default.setAttributes(
            [.posixPermissions: permissions],
            ofItemAtPath: url.path
        )
    }

    /// 寫出序號檔，內容和之前的版本寫的相同
    ///
    /// - Parameters:
    ///   - sequences: 要寫出的內容
    ///   - directory: 放序號檔的目錄
    /// - Throws: 編碼或寫檔失敗時丟出錯誤
    static func writeSequences(_ sequences: MigrationSequences, in directory: URL) throws {
        let fields: [MigrationSequences.CodingKeys: Any?] = [
            .writeIntent: sequences.writeIntent,
            .secondaryApplied: sequences.secondaryApplied,
            .unresolvedMismatch: sequences.unresolvedMismatch,
            .unfinishedLaunchCount: sequences.unfinishedLaunchCount,
            .keepsLedgerOnRebuild: sequences.keepsLedgerOnRebuild,
        ]
        var object: [String: Any] = [:]
        for (key, value) in fields {
            object[key.stringValue] = value
        }
        try JSONSerialization.data(withJSONObject: object)
            .write(to: sequenceFileURL(in: directory), options: .atomic)
    }

    /// 取得狀態檔的位置
    ///
    /// - Parameter directory: 放狀態檔的目錄
    /// - Returns: 狀態檔的位置
    static func stateFileURL(in directory: URL) -> URL {
        directory.appending(path: "BuyLedger-migration-state.json")
    }

    /// 取得序號檔的位置
    ///
    /// - Parameter directory: 放序號檔的目錄
    /// - Returns: 序號檔的位置
    static func sequenceFileURL(in directory: URL) -> URL {
        directory.appending(path: "BuyLedger-migration-sequence.json")
    }

    /// 讀出檔案內的 JSON 物件
    ///
    /// - Parameter url: 檔案位置
    /// - Returns: 檔案內的物件
    /// - Throws: 讀檔、解析失敗或內容不是物件時丟出錯誤
    static func readObject(at url: URL) throws -> [String: Any] {
        let data = try Data(contentsOf: url)
        let object = try JSONSerialization.jsonObject(with: data)
        return try #require(object as? [String: Any])
    }
}
