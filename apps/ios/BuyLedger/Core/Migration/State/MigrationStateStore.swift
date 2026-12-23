//
//  MigrationStateStore.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation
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

    /// 兩個檔案在記憶體內的副本
    private let storage: Mutex<Contents>

    // MARK: - Init

    /// 讀取指定資料夾內的狀態檔與序號檔
    ///
    /// - Parameters:
    ///   - directory: 放兩個檔案的資料夾，必須已經存在
    ///   - writerBuild: 目前 App 的組建版號
    ///   - writeFile: 把內容寫進指定檔案，預設一次替換整個檔案
    init(
        directory: URL,
        writerBuild: String,
        writeFile: @escaping WriteFile = { data, url in
            try data.write(to: url, options: .atomic)
        }
    ) {
        let stateURL = directory.appending(path: "BuyLedger-migration-state.json")
        let sequenceURL = directory.appending(path: "BuyLedger-migration-sequence.json")
        let state = Self.readState(at: stateURL)
        let sequences = Self.readSequences(at: sequenceURL)
        stateFileURL = stateURL
        sequenceFileURL = sequenceURL
        self.writerBuild = writerBuild
        self.writeFile = writeFile
        storage = Mutex(
            Contents(
                access: state.access,
                stateData: state.data,
                sequences: sequences.sequences,
                sequenceData: sequences.data
            )
        )
    }
}

// MARK: - Nested Types

extension MigrationStateStore {

    /// 把內容寫進指定檔案
    typealias WriteFile = @Sendable (Data, URL) throws -> Void

    /// 狀態檔的讀取結果
    enum Access: Equatable, Sendable {

        /// 有可用的狀態
        ///
        /// - Parameter state: 狀態檔的內容
        case established(MigrationState)

        /// 沒有狀態檔或讀不懂，還沒重新建立
        case notEstablished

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
}

// MARK: - Internal Method

extension MigrationStateStore {

    /// 沒有可用的狀態檔時，依共用資料庫的紀錄推斷狀態並寫檔
    ///
    /// - Parameter markers: 從共用資料庫讀到的紀錄
    /// - Returns: 需要記錄「狀態檔遺失」時回傳 `true`
    /// - Throws: 狀態檔由較新版本寫入時丟 `.newerSchema`，寫檔失敗時丟 `.writeFailed`
    func establish(from markers: SharedDatabaseMarkers) throws(MigrationStateError) -> Bool {
        try storage.withLock { contents throws(MigrationStateError) -> Bool in
            switch contents.access {
            case .established:
                return false

            case .newerSchema(let version):
                throw .newerSchema(version: version)

            case .notEstablished:
                let state = Self.makeInferredState(from: markers, writerBuild: writerBuild)
                contents.stateData = try writeStateFile(state, updating: contents.stateData)
                contents.access = .established(state)
                if case .readable = markers {
                    return true
                }
                return false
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

    /// 記錄改用共用資料庫為主
    ///
    /// - Parameter time: 切換的時間
    /// - Throws: 沒有可改寫的狀態檔或寫檔失敗時丟出 `MigrationStateError`
    func recordSwitch(at time: EpochMilliseconds) throws(MigrationStateError) {
        try updateState { state in
            state.primaryStore = .shared
            state.hasUnlandedSharedData = true
            state.switchedAt = time
            return true
        }
    }

    /// 開始移開共用資料庫，同時改回以 SwiftData 為主
    ///
    /// - Parameters:
    ///   - directoryName: 移開後存放的目錄名
    ///   - landedAt: 資料寫回 SwiftData 的時間，`nil` 時保留原本的值
    /// - Throws: 沒有可改寫的狀態檔或寫檔失敗時丟出 `MigrationStateError`
    func beginMoveAside(
        to directoryName: String,
        landedAt: EpochMilliseconds?
    ) throws(MigrationStateError) {
        try updateState { state in
            state.pendingMoveAsideDirectoryName = directoryName
            state.primaryStore = .swiftData
            if let landedAt {
                state.landedAt = landedAt
            }
            return true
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

    /// 記下另一個資料庫已經套用到的序號
    ///
    /// - Parameter sequence: 已經套用到的序號
    /// - Throws: 狀態檔由較新版本寫入時丟 `.newerSchema`，寫檔失敗時丟 `.writeFailed`
    func recordSecondaryApplied(_ sequence: Int64) throws(MigrationStateError) {
        try updateSequences { $0.secondaryApplied = sequence }
    }
}

// MARK: - Private Method

private extension MigrationStateStore {

    /// 讀取狀態檔
    ///
    /// - Parameter url: 狀態檔的位置
    /// - Returns: 讀取結果，以及可以改寫時的原始內容
    static func readState(at url: URL) -> (access: Access, data: Data?) {
        do {
            let data = try Data(contentsOf: url)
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
            // 檔案不存在或讀不懂時一律由 `establish` 重新推斷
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
        let isSharedPrimary: Bool
        var switchedTime: EpochMilliseconds?
        var landedTime: EpochMilliseconds?
        switch markers {
        case .missing:
            isSharedPrimary = false

        case .unreadable:
            // 無法確認時當成共用資料庫有資料，避免被當成可以覆寫
            isSharedPrimary = true

        case .readable(let switchedAt, let landedAt):
            switchedTime = switchedAt
            landedTime = landedAt
            if let switchedAt {
                // 時間相同時無法判斷先後，當成還沒寫回
                isSharedPrimary = landedAt.map { $0.value <= switchedAt.value } ?? true
            } else {
                isSharedPrimary = false
            }
        }

        return MigrationState(
            primaryStore: isSharedPrimary ? .shared : .swiftData,
            writerBuild: writerBuild,
            hasUnlandedSharedData: isSharedPrimary,
            switchedAt: switchedTime,
            landedAt: landedTime
        )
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

    /// 把狀態寫進檔案與儲存裝置
    ///
    /// - Parameters:
    ///   - state: 要寫入的狀態
    ///   - original: 原本的檔案內容，沒有時為 `nil`
    /// - Returns: 寫入的檔案內容
    /// - Throws: 寫檔失敗時丟 `.writeFailed`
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
        ]
        do {
            let data = try Self.makeFileData(updating: original, with: fields)
            try writeFile(data, stateFileURL)
            try stateFileURL.synchronizeToStorage()
            try stateFileURL.deletingLastPathComponent().synchronizeToStorage()
            return data
        } catch {
            throw .writeFailed(underlying: error as NSError)
        }
    }

    /// 在鎖內改寫狀態，每次寫檔都帶上目前的組建版號
    ///
    /// - Parameter change: 修改狀態，需要寫檔時回傳 `true`
    /// - Throws: 沒有可改寫的狀態檔或寫檔失敗時丟出 `MigrationStateError`
    func updateState(_ change: (inout MigrationState) -> Bool) throws(MigrationStateError) {
        try storage.withLock { contents throws(MigrationStateError) in
            switch contents.access {
            case .established(var state):
                guard change(&state) else {
                    return
                }

                state.writerBuild = writerBuild
                contents.stateData = try writeStateFile(state, updating: contents.stateData)
                contents.access = .established(state)

            case .notEstablished:
                throw .notEstablished

            case .newerSchema(let version):
                throw .newerSchema(version: version)
            }
        }
    }

    /// 在鎖內改寫序號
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

            var sequences = contents.sequences
                ?? MigrationSequences(writeIntent: 0, secondaryApplied: 0)
            change(&sequences)
            let fields: [MigrationSequences.CodingKeys: Any?] = [
                .writeIntent: sequences.writeIntent,
                .secondaryApplied: sequences.secondaryApplied,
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
