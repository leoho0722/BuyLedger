//
//  LaunchRecordStore.swift
//  BuyLedger
//
//  Created by Leo Ho on 2027/1/2.
//

import Foundation
import OSLog
import Synchronization

/// 讀寫啟動紀錄；整個行程只能有一份，否則兩份記憶體內的內容會互相蓋掉
final class LaunchRecordStore: Sendable {

    // MARK: - Properties

    /// 啟動紀錄的檔案
    private let fileURL: URL

    /// 把內容寫進指定檔案
    private let writeFile: WriteFile

    /// 把檔案或目錄確實存到儲存裝置
    private let synchronize: Synchronize

    /// 記下讀寫失敗，內容不含路徑與錯誤的訊息
    private let logWarning: LogWarning

    /// 由鎖保護的內容，第一次使用時才讀檔
    private let storage = Mutex<Contents?>(nil)

    // MARK: - Init

    /// 指定檔案與寫入方式，建立時不讀檔
    ///
    /// - Parameters:
    ///   - fileURL: 啟動紀錄的檔案
    ///   - writeFile: 把內容寫進指定檔案，預設一次替換整個檔案
    ///   - synchronize: 把檔案或目錄確實存到儲存裝置
    ///   - logWarning: 記下讀寫失敗
    init(
        fileURL: URL,
        writeFile: @escaping WriteFile = { data, url in
            try data.write(to: url, options: .atomic)
        },
        synchronize: @escaping Synchronize = { try $0.synchronizeToStorage() },
        logWarning: @escaping LogWarning = {
            AppLogger.persistence.error("\($0, privacy: .public)")
        }
    ) {
        self.fileURL = fileURL
        self.writeFile = writeFile
        self.synchronize = synchronize
        self.logWarning = logWarning
    }
}

// MARK: - Nested Types

extension LaunchRecordStore {

    /// 把內容寫進指定檔案
    typealias WriteFile = @Sendable (Data, URL) throws -> Void

    /// 把檔案或目錄確實存到儲存裝置
    typealias Synchronize = @Sendable (URL) throws -> Void

    /// 記下一則警告
    typealias LogWarning = @Sendable (String) -> Void
}

private extension LaunchRecordStore {

    /// 記憶體內的內容
    struct Contents: Sendable {

        /// 啟動紀錄
        var record: LaunchRecord

        /// 檔案是否確定和 `record` 相同；不確定時，內容沒有改變也要再寫一次
        var isStored: Bool
    }
}

// MARK: - Computed Properties

extension LaunchRecordStore {

    /// 目前的紀錄
    var record: LaunchRecord {
        storage.withLock { loadIfNeeded(&$0).record }
    }
}

// MARK: - Internal Method

extension LaunchRecordStore {

    /// 修改紀錄並寫進儲存裝置，沒有修改的項目不變
    ///
    /// - Parameter change: 要做的修改
    /// - Returns: 修改後的內容確定已經存下時為 `true`；內容原本就相同時不寫檔
    func update(_ change: (inout LaunchRecord) -> Void) -> Bool {
        storage.withLock { stored in
            var contents = loadIfNeeded(&stored)
            var record = contents.record
            change(&record)
            guard record != contents.record || !contents.isStored else {
                return true
            }

            let isStored = save(record, in: &contents)
            stored = contents
            return isStored
        }
    }
}

// MARK: - Private Method

private extension LaunchRecordStore {

    /// 還沒讀過檔案時讀取；讀不懂時換成新的紀錄，當成開啟過帳本，舊版留下的檔案也都保留
    ///
    /// - Parameter stored: 記憶體內的內容
    /// - Returns: 讀到的內容
    func loadIfNeeded(_ stored: inout Contents?) -> Contents {
        if let stored {
            return stored
        }

        var contents: Contents
        do {
            let data = try Data(contentsOf: fileURL)
            let record = try JSONDecoder().decode(LaunchRecord.self, from: data)
            contents = Contents(record: record, isStored: true)
        } catch CocoaError.fileReadNoSuchFile {
            contents = Contents(record: LaunchRecord(), isStored: true)
        } catch {
            logWarning("讀不懂啟動紀錄：\(describe(error))")
            let record = LaunchRecord(hasOpenedLedger: true, legacyFiles: .kept)
            contents = Contents(record: record, isStored: false)
            _ = save(record, in: &contents)
        }
        stored = contents
        return contents
    }

    /// 寫入紀錄；檔案沒有換成新的內容時，記憶體也維持原本的內容
    ///
    /// - Parameters:
    ///   - record: 要寫入的紀錄
    ///   - contents: 記憶體內的內容
    /// - Returns: 新的內容確定已經存下時為 `true`
    func save(_ record: LaunchRecord, in contents: inout Contents) -> Bool {
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try writeFile(try JSONEncoder().encode(record), fileURL)
        } catch {
            logWarning("沒有寫入啟動紀錄：\(describe(error))")
            return false
        }

        let previousMove = contents.record.unfinishedMove
        contents = Contents(record: record, isStored: false)
        do {
            try synchronize(fileURL)
            try synchronize(fileURL.deletingLastPathComponent())
            contents.isStored = true
        } catch {
            logWarning("不確定啟動紀錄已經存下：\(describe(error))")
            // 斷電後可能回到之前的內容，所以移開只要還可能存在，就不可以當成已經取消
            contents.record.unfinishedMove = record.unfinishedMove ?? previousMove
        }
        return contents.isStored
    }

    /// 錯誤的種類，不含可能帶有路徑的訊息
    ///
    /// - Parameter error: 讀寫檔案的錯誤
    /// - Returns: 錯誤的 `domain` 與 `code`
    func describe(_ error: any Error) -> String {
        let error = error as NSError
        return "\(error.domain) \(error.code)"
    }
}
