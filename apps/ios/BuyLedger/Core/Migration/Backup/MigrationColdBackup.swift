//
//  MigrationColdBackup.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation
import SQLite3

/// 把 SwiftData 的資料庫複製成冷備份
struct MigrationColdBackup: Sendable {

    // MARK: - Properties

    /// 要備份的資料庫檔案
    private let storeURL: URL

    /// 存放所有冷備份的資料夾
    private let directory: URL

    /// 取得目前時間，用在備份目錄名
    private let now: @Sendable () -> Date

    /// 檢查備份檔是否完整
    private let checkIntegrity: IntegrityCheck

    /// 還沒驗證完的備份目錄名開頭
    private let unfinishedPrefix = ".partial-"

    // MARK: - Init

    /// 建立指定來源與存放位置的冷備份工具
    ///
    /// - Parameters:
    ///   - storeURL: 要備份的資料庫檔案
    ///   - directory: 存放所有冷備份的資料夾，寫備份時不存在就建立
    ///   - now: 取得目前時間
    ///   - checkIntegrity: 檢查備份檔是否完整，預設執行 `PRAGMA integrity_check`
    init(
        storeURL: URL,
        directory: URL,
        now: @escaping @Sendable () -> Date,
        checkIntegrity: @escaping IntegrityCheck = { url throws(MigrationBackupError) in
            try SQLiteConnection(url: url, flags: SQLITE_OPEN_READONLY).passesIntegrityCheck()
        }
    ) {
        self.storeURL = storeURL
        self.directory = directory
        self.now = now
        self.checkIntegrity = checkIntegrity
    }
}

// MARK: - Nested Types

extension MigrationColdBackup {

    /// 檢查指定的備份檔，完整時回傳 `true`
    typealias IntegrityCheck = @Sendable (URL) throws(MigrationBackupError) -> Bool
}

// MARK: - Internal Method

extension MigrationColdBackup {

    /// 刪掉寫到一半就中斷的暫存備份
    ///
    /// - Throws: 讀不到備份資料夾時丟 `.directoryReadFailed`，刪不掉暫存備份時丟 `.removalFailed`
    func removeUnfinishedBackups() throws(MigrationBackupError) {
        for name in try entryNames() where name.hasPrefix(unfinishedPrefix) {
            do {
                try FileManager.default.removeItem(at: directory.appending(path: name))
            } catch {
                throw .removalFailed(fileName: name, underlying: error as NSError)
            }
        }
    }

    /// 取得匯入前的原始備份，已經有就直接回傳，沒有才寫一份
    ///
    /// - Returns: 原始備份的目錄
    /// - Throws: 讀不到備份資料夾，或備份寫不出來、驗證不過時丟出 `MigrationBackupError`
    /// - Note: 原始備份不會被覆寫，也不會被刪除
    func prepareOriginal() throws(MigrationBackupError) -> URL {
        let prefix = "original-"
        // 清單由新到舊，最後一個是最早寫的那份
        if let name = try backupNames(withPrefixes: [prefix]).last {
            return directory.appending(path: name, directoryHint: .isDirectory)
        }
        return try writeBackup(named: prefix + now().formatted(.compactUTCTimestamp))
    }

    /// 產生一份新備份的目錄名；先記下名稱再寫備份，中斷後才認得出是同一份
    ///
    /// - Parameter purpose: 備份的用途
    /// - Returns: 用途加上目前時間的目錄名
    func makeName(for purpose: MigrationBackupPurpose) -> String {
        "\(purpose.rawValue)-" + now().formatted(.compactUTCTimestamp)
    }

    /// 判斷指定名稱的備份是否已經寫好
    ///
    /// - Parameter name: 備份的目錄名
    /// - Returns: 已經寫好時為 `true`；寫到一半的不算
    func hasBackup(named name: String) -> Bool {
        let path = directory.appending(path: name).path(percentEncoded: false)
        return FileManager.default.fileExists(atPath: path)
    }

    /// 寫一份指定名稱的冷備份，已經寫好時不重寫；原始備份以外只留最新兩份
    ///
    /// - Parameter name: `makeName(for:)` 產生的目錄名
    /// - Throws: 備份寫不出來或驗證不過時丟出 `MigrationBackupError`
    func prepareBackup(named name: String) throws(MigrationBackupError) {
        guard !hasBackup(named: name) else {
            return
        }

        _ = try writeBackup(named: name)
        let names = (try? replaceableBackupNames()) ?? []  // 失敗可忽略，因為新備份已經寫好
        // 剛寫好的那份一定保留 (裝置時間倒退時它不是最新的)，其他備份只再留最新一份
        for oldName in names.filter({ $0 != name }).dropFirst() {
            // 失敗可忽略，下次再刪
            try? FileManager.default.removeItem(at: directory.appending(path: oldName))
        }
    }

    /// 刪掉原始備份以外的冷備份，原始備份一定保留
    ///
    /// - Throws: 讀不到備份資料夾時丟 `.directoryReadFailed`，刪不掉時丟 `.removalFailed`
    func removeReplaceableBackups() throws(MigrationBackupError) {
        for name in try replaceableBackupNames() {
            do {
                try FileManager.default.removeItem(at: directory.appending(path: name))
            } catch {
                throw .removalFailed(fileName: name, underlying: error as NSError)
            }
        }
    }
}

// MARK: - Private Method

private extension MigrationColdBackup {

    /// 列出備份資料夾內的項目名稱，資料夾還不存在時是空的
    ///
    /// - Returns: 檔案與目錄的名稱，含隱藏項目
    /// - Throws: 讀不到資料夾時丟 `.directoryReadFailed`
    func entryNames() throws(MigrationBackupError) -> [String] {
        let path = directory.path(percentEncoded: false)
        guard FileManager.default.fileExists(atPath: path) else {
            return []
        }

        do {
            return try FileManager.default.contentsOfDirectory(atPath: path)
        } catch {
            throw .directoryReadFailed(underlying: error as NSError)
        }
    }

    /// 找出原始備份以外的正式備份，由新到舊排列
    ///
    /// - Returns: 目錄名
    /// - Throws: 讀不到備份資料夾時丟 `.directoryReadFailed`
    func replaceableBackupNames() throws(MigrationBackupError) -> [String] {
        try backupNames(withPrefixes: MigrationBackupPurpose.allCases.map { "\($0.rawValue)-" })
    }

    /// 找出指定開頭的正式備份，依名稱上的時間由新到舊排列
    ///
    /// - Parameter prefixes: 要找的目錄名開頭
    /// - Returns: 目錄名，開頭之後不是時間字串的項目不算
    /// - Throws: 讀不到備份資料夾時丟 `.directoryReadFailed`
    func backupNames(withPrefixes prefixes: [String]) throws(MigrationBackupError) -> [String] {
        try entryNames()
            .filter { name in
                prefixes.contains {
                    name.hasPrefix($0)
                        && name.dropFirst($0.count).wholeMatch(of: /[0-9]{8}T[0-9]{9}Z/) != nil
                }
            }
            .sorted { lhs, rhs in
                // 結尾的時間字串固定 19 個字元，字母順序就是時間先後
                lhs.suffix(19) > rhs.suffix(19)
            }
    }

    /// 寫到暫存目錄，驗證通過後才改成正式名稱
    ///
    /// - Parameter name: 正式的目錄名
    /// - Returns: 正式的備份目錄
    /// - Throws: 任何一步失敗時丟出 `MigrationBackupError`，同名目錄已存在時丟 `.renameFailed`
    func writeBackup(named name: String) throws(MigrationBackupError) -> URL {
        let unfinished = directory.appending(
            path: unfinishedPrefix + name,
            directoryHint: .isDirectory
        )
        let backup = directory.appending(path: name, directoryHint: .isDirectory)

        do {
            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )
            try FileManager.default.createDirectory(
                at: unfinished,
                withIntermediateDirectories: false
            )
        } catch {
            throw .directoryCreationFailed(underlying: error as NSError)
        }
        defer {
            try? FileManager.default.removeItem(at: unfinished)  // 失敗可忽略，因為下次啟動會清掉
        }

        try writeVerifiedCopy(into: unfinished)
        do {
            try FileManager.default.moveItem(at: unfinished, to: backup)
        } catch {
            throw .renameFailed(fileName: name, underlying: error as NSError)
        }
        try synchronize(directory)
        return backup
    }

    /// 把資料庫複製進暫存目錄，確認完整後寫進儲存裝置
    ///
    /// - Parameter unfinished: 這次備份的暫存目錄
    /// - Throws: 複製、驗證或寫入儲存裝置失敗時丟出 `MigrationBackupError`
    func writeVerifiedCopy(into unfinished: URL) throws(MigrationBackupError) {
        let fileName = storeURL.lastPathComponent
        let copy = unfinished.appending(path: fileName, directoryHint: .notDirectory)

        // 用 do 限定連線的範圍，離開時兩條連線都關閉，之後才能驗證
        do {
            // 來源只能經 SQLite 讀：直接開關檔案會讓同一個行程的 SQLite 失去檔案鎖
            let source = try SQLiteConnection(url: storeURL, flags: SQLITE_OPEN_READONLY)
            let destination = try SQLiteConnection(
                url: copy,
                flags: SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE
            )
            try source.copy(to: destination)
            try destination.useRollbackJournal()
        }

        guard try checkIntegrity(copy) else {
            throw .integrityCheckFailed
        }

        for suffix in ["-wal", "-shm", "-journal"] {
            let path = unfinished.appending(path: fileName + suffix).path(percentEncoded: false)
            guard !FileManager.default.fileExists(atPath: path) else {
                throw .sidecarFileRemaining(fileName: fileName + suffix)
            }
        }

        try synchronize(copy)
        try synchronize(unfinished)
    }

    /// 等檔案或目錄的內容寫進儲存裝置
    ///
    /// - Parameter url: 已經沒有 SQLite 連線開著的檔案或目錄
    /// - Throws: 寫入失敗時丟 `.synchronizationFailed`
    func synchronize(_ url: URL) throws(MigrationBackupError) {
        do {
            try url.synchronizeToStorage()
        } catch {
            throw .synchronizationFailed(
                fileName: url.lastPathComponent,
                underlying: error as NSError
            )
        }
    }
}
