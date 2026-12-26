//
//  MigrationStateStore.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation
import OSLog
import Synchronization

/// 讀寫遷移狀態檔與序號檔
///
/// 建立時讀一次兩個檔案，之後以記憶體的副本為準；更新與寫檔在同一把鎖內完成
final class MigrationStateStore: Sendable {

    // MARK: - Properties

    /// 這個版本能讀寫的狀態檔格式版本
    private static let supportedSchemaVersion = 1

    /// 狀態檔的位置
    private let stateFileURL: URL

    /// 序號檔的位置
    private let sequenceFileURL: URL

    /// 目前 App 的組建版號
    private let writerBuild: String

    /// 把內容寫進指定檔案
    private let writeFile: WriteFile

    /// 把檔案或資料夾確實存到儲存裝置
    private let synchronize: Synchronize

    /// 兩個檔案在記憶體內的副本
    private let storage: Mutex<Contents>

    // MARK: - Init

    /// 讀取指定資料夾內的狀態檔與序號檔
    ///
    /// - Parameters:
    ///   - directory: 放兩個檔案的資料夾，必須已經存在
    ///   - writerBuild: 目前 App 的組建版號
    ///   - writeFile: 把內容寫進指定檔案，預設一次替換整個檔案
    ///   - synchronize: 把檔案或資料夾確實存到儲存裝置，只用在狀態檔
    init(
        directory: URL,
        writerBuild: String,
        writeFile: @escaping WriteFile = { data, url in
            try data.write(to: url, options: .atomic)
        },
        synchronize: @escaping Synchronize = { try $0.synchronizeToStorage() }
    ) {
        let stateURL = directory.appending(path: "BuyLedger-migration-state.json")
        let sequenceURL = directory.appending(path: "BuyLedger-migration-sequence.json")
        let sequences = Self.readSequences(at: sequenceURL)
        var contents = Contents(
            access: .unreadable,
            sequences: sequences.sequences,
            sequenceData: sequences.data
        )
        do throws(MigrationStateError) {
            (contents.access, contents.stateData) = try Self.readState(at: stateURL)
        } catch {
            // 維持 `.unreadable`，由 `reloadIfUnreadable` 再讀一次並回報原因
        }
        stateFileURL = stateURL
        sequenceFileURL = sequenceURL
        self.writerBuild = writerBuild
        self.writeFile = writeFile
        self.synchronize = synchronize
        storage = Mutex(contents)
    }
}

// MARK: - Nested Types

extension MigrationStateStore {

    /// 把內容寫進指定檔案
    typealias WriteFile = @Sendable (Data, URL) throws -> Void

    /// 把檔案或資料夾確實存到儲存裝置
    typealias Synchronize = @Sendable (URL) throws -> Void

    /// 狀態檔的讀取結果
    enum Access: Equatable, Sendable {

        /// 有可用的狀態
        ///
        /// - Parameter state: 狀態檔的內容
        case established(MigrationState)

        /// 沒有狀態檔或讀不懂，還沒重新建立
        case notEstablished

        /// 狀態檔存在但讀不到，不能確定內容，因此不改寫
        case unreadable

        /// 狀態檔由較新版本的 App 寫入
        ///
        /// - Parameter version: 狀態檔的格式版本
        case newerSchema(version: Int)
    }

    /// 兩個檔案在記憶體內的副本
    private struct Contents: Sendable {

        /// 狀態檔的讀取結果
        var access: Access

        /// 狀態檔的原始內容，改寫時用來保留不認得的欄位
        var stateData: Data?

        /// 序號檔的內容
        var sequences: MigrationSequences?

        /// 序號檔的原始內容，改寫時用來保留不認得的欄位
        var sequenceData: Data?
    }

    /// 只讀出狀態檔的格式版本
    private struct SchemaHeader: Decodable {

        /// 狀態檔的格式版本
        let schemaVersion: Int
    }
}

// MARK: - Computed Properties

extension MigrationStateStore {

    /// 目前的狀態
    var access: Access {
        storage.withLock { $0.access }
    }

    /// 目前的序號，序號檔不存在或讀不懂時為 `nil`
    var sequences: MigrationSequences? {
        storage.withLock { $0.sequences }
    }

    /// 還沒有狀態檔，或之前推斷時打不開共用資料庫，讀得到它的紀錄時要推斷
    var isInferenceNeeded: Bool {
        switch access {
        case .notEstablished:
            true

        case .established(let state):
            state.isPrimaryUnconfirmed

        case .unreadable, .newerSchema:
            false
        }
    }
}

// MARK: - Internal Method

extension MigrationStateStore {

    /// 之前讀不到狀態檔時再讀一次
    ///
    /// - Throws: 仍然讀不到時丟 `.readFailed`
    func reloadIfUnreadable() throws(MigrationStateError) {
        try storage.withLock { contents throws(MigrationStateError) in
            guard contents.access == .unreadable else {
                return
            }

            (contents.access, contents.stateData) = try Self.readState(at: stateFileURL)
        }
    }

    /// 狀態檔不存在或讀不懂時，依共用資料庫的紀錄推斷狀態並寫檔；推斷時打不開共用資料庫的，讀得到之後重新推斷
    ///
    /// - Parameter markers: 從共用資料庫讀到的紀錄
    /// - Throws: 狀態檔由較新版本寫入時丟 `.newerSchema`，讀不到時丟 `.notEstablished`，
    ///   寫檔失敗時丟 `.writeFailed` 或 `.outcomeUnknown`
    func establish(from markers: SharedDatabaseMarkers) throws(MigrationStateError) {
        try storage.withLock { contents throws(MigrationStateError) in
            switch contents.access {
            case .established(var state):
                guard state.isPrimaryUnconfirmed, case .readable = markers else {
                    return
                }
                let inferredState = Self.makeInferredState(from: markers, writerBuild: writerBuild)
                state.primaryStore = inferredState.primaryStore
                state.hasUnlandedSharedData = inferredState.hasUnlandedSharedData
                state.switchedAt = inferredState.switchedAt
                state.landedAt = inferredState.landedAt
                state.writerBuild = writerBuild
                try save(state, updating: contents.stateData, in: &contents)

            case .newerSchema(let version):
                throw .newerSchema(version: version)

            case .unreadable:
                throw .notEstablished

            case .notEstablished:
                let state = Self.makeInferredState(from: markers, writerBuild: writerBuild)
                try save(state, updating: contents.stateData, in: &contents)
            }
        }
    }

    /// 以 SwiftData 為主啟動時記下目前的組建版號
    ///
    /// - Throws: 沒有可改寫的狀態檔或寫檔失敗時丟出 `MigrationStateError`
    func recordLaunchOnSwiftData() throws(MigrationStateError) {
        try updateState { state in
            state.primaryStore == .swiftData && state.writerBuild != writerBuild
        }
    }

    /// 開始匯入之前計入一次還沒結束的匯入
    ///
    /// - Throws: 沒有可改寫的狀態檔或寫檔失敗時丟出 `MigrationStateError`
    func recordImportStart() throws(MigrationStateError) {
        try updateState { state in
            state.unfinishedImportCount += 1
            return true
        }
    }

    /// 匯入結束或使用者要求重試時，清除沒有結束的匯入次數
    ///
    /// - Throws: 沒有可改寫的狀態檔或寫檔失敗時丟出 `MigrationStateError`
    func clearUnfinishedImports() throws(MigrationStateError) {
        try updateState { state in
            guard state.unfinishedImportCount != 0 else {
                return false
            }

            state.unfinishedImportCount = 0
            return true
        }
    }

    /// 記錄改用共用資料庫為主
    ///
    /// - Parameter time: 切換的時間，要晚於上次寫回 SwiftData 的時間，否則看不出還有資料要寫回
    /// - Throws: 還沒做完移開共用資料庫時丟 `.moveAsidePending`；
    ///   沒有可改寫的狀態檔或寫檔失敗時丟出其他的 `MigrationStateError`
    func recordSwitch(at time: EpochMilliseconds) throws(MigrationStateError) {
        try updateState { state throws(MigrationStateError) in
            guard state.pendingMoveAsideDirectoryName == nil else {
                throw .moveAsidePending
            }

            state.primaryStore = .shared
            state.hasUnlandedSharedData = true
            state.switchedAt = time
            state.lastSwitchAttemptSourceChecksum = nil
            // 之前的次數屬於匯入與切換；留著會讓接下來的對齊不執行
            state.unfinishedImportCount = 0
            return true
        }
    }

    /// 記下切換中止當時的來源，下次啟動來源沒有改變時不再重建共用資料庫
    ///
    /// - Parameter sourceChecksum: SwiftData 的資料集 checksum，算不出來時為 `nil`
    /// - Throws: 沒有可改寫的狀態檔或寫檔失敗時丟出 `MigrationStateError`
    func recordSwitchAttempt(sourceChecksum: String?) throws(MigrationStateError) {
        try updateState { state in
            guard state.lastSwitchAttemptSourceChecksum != sourceChecksum else {
                return false
            }

            state.lastSwitchAttemptSourceChecksum = sourceChecksum
            return true
        }
    }

    /// 記錄共用資料庫的資料已經全部寫回 SwiftData，改回以 SwiftData 為主
    ///
    /// 三個欄位在同一次寫檔改變，中斷時不會只改到一部分
    ///
    /// - Parameter time: 寫回完成的時間，要晚於切換的時間
    /// - Throws: 沒有可改寫的狀態檔或寫檔失敗時丟出 `MigrationStateError`
    func recordLanding(at time: EpochMilliseconds) throws(MigrationStateError) {
        try updateState { state in
            state.primaryStore = .swiftData
            state.hasUnlandedSharedData = false
            state.landedAt = time
            return true
        }
    }

    /// 開始移開共用資料庫，同時改回以 SwiftData 為主
    ///
    /// - Parameters:
    ///   - directoryName: 移開後存放的目錄名
    ///   - landedAt: 資料寫回 SwiftData 的時間，`nil` 時保留原本的值
    /// - Throws: 以共用資料庫為主又沒有寫回時間時丟 `.sharedStoreIsPrimary`，共用資料庫是使用者目前的資料；
    ///   沒有可改寫的狀態檔或寫檔失敗時丟出其他的 `MigrationStateError`
    func beginMoveAside(
        to directoryName: String,
        landedAt: EpochMilliseconds?
    ) throws(MigrationStateError) {
        try updateState { state throws(MigrationStateError) in
            guard landedAt != nil || state.primaryStore == .swiftData else {
                throw .sharedStoreIsPrimary
            }

            state.pendingMoveAsideDirectoryName = directoryName
            if state.primaryStore == .shared {
                // 之前的次數屬於對齊，不可以擋住接下來的重新匯入
                state.unfinishedImportCount = 0
            }
            state.primaryStore = .swiftData
            if let landedAt {
                state.landedAt = landedAt
            }
            return true
        }
    }

    /// 狀態檔不能用時，保留原本的檔案並寫一份新的：以 SwiftData 為主，接著移開共用資料庫
    ///
    /// - Parameters:
    ///   - directoryName: 移開後存放的目錄名
    ///   - landedAt: 改回以 SwiftData 為主的時間
    ///   - retainedFileName: 原本的檔案改成的名稱，沒有檔案時不使用
    /// - Throws: 狀態檔可以使用時丟 `.alreadyEstablished`，由較新版本寫入時丟 `.newerSchema`，
    ///   改名或寫檔失敗時丟 `.writeFailed`，檔案維持原狀；不能還原時丟 `.outcomeUnknown`
    func replaceUnusableState(
        movingAsideTo directoryName: String,
        landedAt: EpochMilliseconds,
        retainingFileAs retainedFileName: String
    ) throws(MigrationStateError) {
        try storage.withLock { contents throws(MigrationStateError) in
            switch contents.access {
            case .established:
                throw .alreadyEstablished

            case .newerSchema(let version):
                throw .newerSchema(version: version)

            case .notEstablished, .unreadable:
                break
            }

            let state = MigrationState(
                primaryStore: .swiftData,
                writerBuild: writerBuild,
                hasUnlandedSharedData: true,
                pendingMoveAsideDirectoryName: directoryName,
                landedAt: landedAt
            )
            let retainedURL = stateFileURL.deletingLastPathComponent()
                .appending(path: retainedFileName)
            let isRetained = try moveStateFile(to: retainedURL)
            do throws(MigrationStateError) {
                try save(state, updating: nil, in: &contents)
            } catch {
                if isRetained {
                    restoreStateFile(from: retainedURL)
                }
                throw error
            }
        }
    }

    /// 記錄共用資料庫已經移開完成，沒有進行中的移開時不做事
    ///
    /// - Throws: 沒有可改寫的狀態檔或寫檔失敗時丟出 `MigrationStateError`
    func finishMoveAside() throws(MigrationStateError) {
        try updateState { state in
            guard state.pendingMoveAsideDirectoryName != nil else {
                return false
            }

            state.pendingMoveAsideDirectoryName = nil
            state.hasUnlandedSharedData = false
            return true
        }
    }

    /// 記下打算寫入的序號
    ///
    /// - Parameter sequence: 打算寫入的序號
    /// - Throws: 狀態檔由較新版本寫入時丟 `.newerSchema`，寫檔失敗時丟 `.writeFailed`
    func recordWriteIntent(_ sequence: Int64) throws(MigrationStateError) {
        try updateSequences { $0.writeIntent = sequence }
    }

    /// 記下另一個資料庫處理到哪一筆寫入
    ///
    /// - Parameters:
    ///   - applied: 已經套用到的序號；有寫入沒有套用時為 `nil`，檔案維持原本的值
    ///   - unresolvedMismatch: 結果不同、還沒比對的最後一筆，沒有時為 `nil`
    /// - Throws: 狀態檔由較新版本寫入時丟 `.newerSchema`，寫檔失敗時丟 `.writeFailed`
    func recordSecondaryResult(
        applied: Int64?,
        unresolvedMismatch: Int64?
    ) throws(MigrationStateError) {
        try updateSequences { sequences in
            if let applied {
                sequences.secondaryApplied = applied
            }
            sequences.unresolvedMismatch = unresolvedMismatch
        }
    }

    /// 開啟或移開共用資料庫之前，計入一次還沒做完準備的啟動
    ///
    /// - Throws: 狀態檔由較新版本寫入時丟 `.newerSchema`，寫檔失敗時丟 `.writeFailed`
    func recordUnfinishedLaunch() throws(MigrationStateError) {
        try updateSequences { $0.unfinishedLaunchCount += 1 }
    }

    /// 準備真的做完，或使用者要求重試時，清除沒有做完準備的啟動次數
    ///
    /// - Throws: 狀態檔由較新版本寫入時丟 `.newerSchema`，寫檔失敗時丟 `.writeFailed`
    func clearUnfinishedLaunches() throws(MigrationStateError) {
        try updateSequences { $0.unfinishedLaunchCount = 0 }
    }

    /// 記下重建共用資料庫時要不要先移開保留
    ///
    /// - Parameter isKept: 共用資料庫可能是唯一有訂單的一份時為 `true`
    /// - Throws: 狀態檔由較新版本寫入時丟 `.newerSchema`，寫檔失敗時丟 `.writeFailed`
    func recordKeepsLedgerOnRebuild(_ isKept: Bool) throws(MigrationStateError) {
        try updateSequences { $0.keepsLedgerOnRebuild = isKept }
    }
}

// MARK: - Private Method

private extension MigrationStateStore {

    /// 讀取狀態檔
    ///
    /// - Parameter url: 狀態檔的位置
    /// - Returns: 讀取結果，以及可以改寫時的原始內容
    /// - Throws: 檔案存在但讀不到時丟 `.readFailed`
    static func readState(
        at url: URL
    ) throws(MigrationStateError) -> (access: Access, data: Data?) {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return (.notEstablished, nil)
        } catch {
            throw .readFailed(underlying: error as NSError)
        }

        do {
            let version = try JSONDecoder().decode(SchemaHeader.self, from: data).schemaVersion
            guard version <= supportedSchemaVersion else {
                return (.newerSchema(version: version), nil)
            }
            guard version == supportedSchemaVersion else {
                return (.notEstablished, nil)
            }

            var state = try JSONDecoder().decode(MigrationState.self, from: data)
            // 兩個欄位互相矛盾時，當成共用資料庫有還沒寫回的資料，才不會漏掉
            if state.primaryStore == .shared {
                state.hasUnlandedSharedData = true
            } else if state.hasUnlandedSharedData && state.pendingMoveAsideDirectoryName == nil {
                state.primaryStore = .shared
            }
            return (.established(state), data)
        } catch {
            // 讀不懂時由 `establish` 重新推斷
            return (.notEstablished, nil)
        }
    }

    /// 讀取序號檔
    ///
    /// - Parameter url: 序號檔的位置
    /// - Returns: 序號與原始內容，檔案不存在或讀不懂時兩者都是 `nil`
    static func readSequences(at url: URL) -> (sequences: MigrationSequences?, data: Data?) {
        do {
            let data = try Data(contentsOf: url)
            return (try JSONDecoder().decode(MigrationSequences.self, from: data), data)
        } catch {
            return (nil, nil)
        }
    }

    /// 依共用資料庫的紀錄推斷狀態
    ///
    /// - Parameters:
    ///   - markers: 從共用資料庫讀到的紀錄
    ///   - writerBuild: 目前 App 的組建版號
    /// - Returns: 推斷出的狀態
    static func makeInferredState(
        from markers: SharedDatabaseMarkers,
        writerBuild: String
    ) -> MigrationState {
        var state = MigrationState(
            primaryStore: markers.indicatesSharedPrimary ? .shared : .swiftData,
            writerBuild: writerBuild,
            hasUnlandedSharedData: markers.indicatesSharedPrimary
        )
        if case .readable(let switchedAt, let landedAt) = markers {
            state.switchedAt = switchedAt
            state.landedAt = landedAt
        }
        return state
    }

    /// 只改認得的欄位，產生新的檔案內容
    ///
    /// - Parameters:
    ///   - original: 原本的檔案內容，沒有時為 `nil`
    ///   - fields: 要寫入的欄位，值為 `nil` 的欄位會移除
    /// - Returns: 新的檔案內容
    /// - Throws: 原本的內容無法解析或新內容無法序列化時丟出錯誤
    static func makeFileData<Key: CodingKey & Hashable>(
        updating original: Data?,
        with fields: [Key: Any?]
    ) throws(any Error) -> Data {
        var object: [String: Any] = [:]
        if let original {
            object = try JSONSerialization.jsonObject(with: original) as? [String: Any] ?? [:]
        }
        for (key, value) in fields {
            object[key.stringValue] = value
        }
        return try JSONSerialization.data(withJSONObject: object, options: .sortedKeys)
    }

    /// 寫入狀態檔並更新記憶體的副本；不能確定檔案內容時改為讀不到，之後以檔案實際的內容為準
    ///
    /// - Parameters:
    ///   - state: 要寫入的狀態
    ///   - original: 原本的檔案內容，沒有時為 `nil`
    ///   - contents: 記憶體的副本，寫檔失敗時維持原狀
    /// - Throws: 寫檔失敗時丟 `.writeFailed` 或 `.outcomeUnknown`
    private func save(
        _ state: MigrationState,
        updating original: Data?,
        in contents: inout Contents
    ) throws(MigrationStateError) {
        do throws(MigrationStateError) {
            contents.stateData = try writeStateFile(state, updating: original)
            contents.access = .established(state)
        } catch {
            if case .outcomeUnknown = error {
                contents.access = .unreadable
                contents.stateData = nil
            }
            throw error
        }
    }

    /// 把狀態寫進檔案與儲存裝置
    ///
    /// - Parameters:
    ///   - state: 要寫入的狀態
    ///   - original: 原本的檔案內容，沒有時為 `nil`
    /// - Returns: 寫入的檔案內容
    /// - Throws: 寫檔失敗時丟 `.writeFailed`，檔案是原本的內容；沒辦法還原時丟 `.outcomeUnknown`
    func writeStateFile(
        _ state: MigrationState,
        updating original: Data?
    ) throws(MigrationStateError) -> Data {
        let fields: [MigrationState.CodingKeys: Any?] = [
            .schemaVersion: Self.supportedSchemaVersion,
            .primaryStore: state.primaryStore.rawValue,
            .writerBuild: state.writerBuild,
            .hasUnlandedSharedData: state.hasUnlandedSharedData,
            .pendingMoveAsideDirectoryName: state.pendingMoveAsideDirectoryName,
            .switchedAt: state.switchedAt?.value,
            .landedAt: state.landedAt?.value,
            .unfinishedImportCount: state.unfinishedImportCount == 0
                ? nil : state.unfinishedImportCount,
            .lastSwitchAttemptSourceChecksum: state.lastSwitchAttemptSourceChecksum,
        ]
        let data: Data
        do {
            data = try Self.makeFileData(updating: original, with: fields)
            try writeFile(data, stateFileURL)
        } catch {
            throw .writeFailed(underlying: error as NSError)
        }

        do {
            try synchronize(stateFileURL)
            try synchronize(stateFileURL.deletingLastPathComponent())
            return data
        } catch {
            guard restoreStateFile(to: original) else {
                throw .outcomeUnknown(underlying: error as NSError)
            }
            throw .writeFailed(underlying: error as NSError)
        }
    }

    /// 把狀態檔改名，讓出原本的位置
    ///
    /// - Parameter url: 改名後的位置
    /// - Returns: 是否有檔案可以改名
    /// - Throws: 改名失敗時丟 `.writeFailed`
    func moveStateFile(to url: URL) throws(MigrationStateError) -> Bool {
        do {
            try FileManager.default.moveItem(at: stateFileURL, to: url)
            return true
        } catch let error as CocoaError where error.code == .fileNoSuchFile {
            return false
        } catch {
            throw .writeFailed(underlying: error as NSError)
        }
    }

    /// 新的狀態檔寫不出來時，把改名的檔案放回原本的位置；放不回去時只留下紀錄
    ///
    /// - Parameter url: 改名後的位置
    func restoreStateFile(from url: URL) {
        do {
            try FileManager.default.moveItem(at: url, to: stateFileURL)
        } catch {
            AppLogger.persistence.error("狀態檔沒有放回原位：\(String(describing: error))")
        }
    }

    /// 把狀態檔還原成原本的內容，讓檔案與記憶體一致；還原的內容也可能存不進儲存裝置，只留下紀錄
    ///
    /// - Parameter original: 原本的檔案內容，原本沒有可用的檔案時為 `nil`
    /// - Returns: 檔案是否已經是原本的內容
    func restoreStateFile(to original: Data?) -> Bool {
        do {
            if let original {
                try writeFile(original, stateFileURL)
            } else {
                try FileManager.default.removeItem(at: stateFileURL)
            }
        } catch {
            AppLogger.persistence.error("狀態檔沒有還原：\(String(describing: error))")
            return false
        }

        do {
            if original != nil {
                try synchronize(stateFileURL)
            }
            try synchronize(stateFileURL.deletingLastPathComponent())
        } catch {
            AppLogger.persistence.error("還原的狀態檔沒有存到儲存裝置：\(String(describing: error))")
        }
        return true
    }

    /// 在鎖內改寫狀態，每次寫檔都帶上目前的組建版號
    ///
    /// - Parameter change: 修改狀態，需要寫檔時回傳 `true`，不可以修改時丟出錯誤
    /// - Throws: 沒有可改寫的狀態檔、不可以修改或寫檔失敗時丟出 `MigrationStateError`
    func updateState(
        _ change: (inout MigrationState) throws(MigrationStateError) -> Bool
    ) throws(MigrationStateError) {
        try storage.withLock { contents throws(MigrationStateError) in
            switch contents.access {
            case .established(var state):
                guard try change(&state) else {
                    return
                }

                state.writerBuild = writerBuild
                try save(state, updating: contents.stateData, in: &contents)

            case .notEstablished, .unreadable:
                throw .notEstablished

            case .newerSchema(let version):
                throw .newerSchema(version: version)
            }
        }
    }

    /// 在鎖內改寫序號檔的欄位，沒有改變時不寫檔
    ///
    /// - Parameter change: 修改序號
    /// - Throws: 狀態檔由較新版本寫入時丟 `.newerSchema`，寫檔失敗時丟 `.writeFailed`
    func updateSequences(
        _ change: (inout MigrationSequences) -> Void
    ) throws(MigrationStateError) {
        try storage.withLock { contents throws(MigrationStateError) in
            if case .newerSchema(let version) = contents.access {
                throw .newerSchema(version: version)
            }

            var sequences = contents.sequences ?? MigrationSequences()
            change(&sequences)
            guard sequences != contents.sequences else {
                return
            }

            let fields: [MigrationSequences.CodingKeys: Any?] = [
                .writeIntent: sequences.writeIntent,
                .secondaryApplied: sequences.secondaryApplied,
                .unresolvedMismatch: sequences.unresolvedMismatch,
                .unfinishedLaunchCount: sequences.unfinishedLaunchCount == 0
                    ? nil : sequences.unfinishedLaunchCount,
                .keepsLedgerOnRebuild: sequences.keepsLedgerOnRebuild ? true : nil,
            ]
            do {
                let data = try Self.makeFileData(updating: contents.sequenceData, with: fields)
                try writeFile(data, sequenceFileURL)
                contents.sequences = sequences
                contents.sequenceData = data
            } catch {
                throw .writeFailed(underlying: error as NSError)
            }
        }
    }
}
