//
//  MigrationStateTestDirectory.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/30.
//

import Foundation

@testable import BuyLedger

/// 測試放遷移狀態檔與序號檔的目錄
struct MigrationStateTestDirectory {

    // MARK: - Properties

    /// 目錄的位置
    let url: URL

    // MARK: - Init

    /// 使用已經存在的目錄
    ///
    /// - Parameter url: 目錄的位置
    init(url: URL) {
        self.url = url
    }

    /// 建立一個空的暫存目錄，使用完要呼叫 `remove()`
    ///
    /// - Throws: 目錄建立失敗時丟出底層檔案錯誤
    init() throws {
        url = URL.temporaryDirectory
            .appending(path: "MigrationState-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
    }
}

// MARK: - Computed Properties

extension MigrationStateTestDirectory {

    /// 狀態檔的位置
    var stateFileURL: URL {
        url.appending(path: "BuyLedger-migration-state.json")
    }

    /// 序號檔的位置
    var sequenceFileURL: URL {
        url.appending(path: "BuyLedger-migration-sequence.json")
    }
}

// MARK: - Internal Method

extension MigrationStateTestDirectory {

    /// 建立版號 200 的儲存
    ///
    /// - Returns: 讀取過該目錄的儲存
    func makeStore() -> MigrationStateStore {
        MigrationStateStore(directory: url, writerBuild: "200")
    }

    /// 建立每次寫檔都失敗的儲存
    ///
    /// - Returns: 讀取過該目錄的儲存
    func makeStoreWithFailingWriter() -> MigrationStateStore {
        MigrationStateStore(directory: url, writerBuild: "200") { _, _ in
            throw MigrationStateStoreTestSupport.WriteError.notWritten
        }
    }

    /// 建立狀態檔可以改成寫不進去、序號檔照常寫入的儲存；換上新的狀態檔之前先寫的內容也寫不進去
    ///
    /// - Parameters:
    ///   - writerBuild: 目前 App 的組建版號
    ///   - isFailing: 狀態檔現在是否寫不進去
    /// - Returns: 讀取過該目錄的儲存
    func makeStoreFailingStateWrite(
        writerBuild: String,
        isFailing: @escaping @Sendable () -> Bool
    ) -> MigrationStateStore {
        let sequenceFileURL = sequenceFileURL
        return MigrationStateStore(
            directory: url,
            writerBuild: writerBuild,
            writeFile: { data, url in
                guard url == sequenceFileURL || !isFailing() else {
                    throw MigrationStateStoreTestSupport.WriteError.notWritten
                }
                try data.write(to: url, options: .atomic)
            }
        )
    }

    /// 讓狀態檔存在但讀不到：在它的位置建立同名的目錄
    ///
    /// - Throws: 目錄建立失敗時丟出底層檔案錯誤
    func makeStateFileUnreadable() throws {
        try FileManager.default.createDirectory(
            at: stateFileURL,
            withIntermediateDirectories: false
        )
    }

    /// 寫出序號檔，內容和之前的版本寫的相同
    ///
    /// - Parameter sequences: 要寫出的內容
    /// - Throws: 編碼或寫檔失敗時丟出錯誤
    func writeSequences(_ sequences: MigrationSequences) throws {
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
            .write(to: sequenceFileURL, options: .atomic)
    }

    /// 刪除目錄；刪不掉時記錄測試失敗
    func remove() {
        TestFileItem(url: url).remove()
    }
}
