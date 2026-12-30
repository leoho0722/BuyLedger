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

    /// 刪除指定檔案
    private let removeFile: RemoveFile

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
    ///   - removeFile: 刪除指定檔案，只用在序號檔
    ///   - synchronize: 把檔案或資料夾確實存到儲存裝置，只用在狀態檔
    init(
        directory: URL,
        writerBuild: String,
        writeFile: @escaping WriteFile = { data, url in
            try data.write(to: url, options: .atomic)
        },
        removeFile: @escaping RemoveFile = { try FileManager.default.removeItem(at: $0) },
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
        self.removeFile = removeFile
        self.synchronize = synchronize
        storage = Mutex(contents)
    }
}

// MARK: - Nested Types

extension MigrationStateStore {

    /// 把內容寫進指定檔案
    typealias WriteFile = @Sendable (Data, URL) throws -> Void

    /// 刪除指定檔案
    typealias RemoveFile = @Sendable (URL) throws -> Void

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

        /// 寫出新的狀態時，讀不到的原檔要改成的名稱；沒有要保留的檔案時為 `nil`
        var retainedFileName: String?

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
                state.retirement = inferredState.retirement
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

    /// 在同一次寫檔記錄改用共用資料庫為主，以及 SwiftData 就此退役
    ///
    /// - Parameters:
    ///   - time: 切換的時間，要晚於上次改回以 SwiftData 為主的時間，否則會被當成還沒切換
    ///   - dataThrough: SwiftData 的資料截至什麼時候；剛確認兩邊相同時和切換的時間相同，
    ///     裝置上沒有 SwiftData 時為 `nil`，這時不記退役
    /// - Throws: 還沒做完移開共用資料庫時丟 `.moveAsidePending`；
    ///   沒有可改寫的狀態檔或寫檔失敗時丟出其他的 `MigrationStateError`
    func recordSwitch(
        at time: EpochMilliseconds,
        legacyDataThrough dataThrough: EpochMilliseconds?
    ) throws(MigrationStateError) {
        try updateState { state throws(MigrationStateError) in
            guard state.pendingMoveAsideDirectoryName == nil else {
                throw .moveAsidePending
            }

            state.primaryStore = .shared
            state.hasUnlandedSharedData = true
            state.switchedAt = time
            if let dataThrough {
                // 退役之後不再寫入 SwiftData，再次退役時停止寫回的時間不變
                let stoppedAt = state.isLegacyStoreRetired
                    ? state.retirement?.writeBackStoppedAt ?? time
                    : time
                state.retirement = LegacyStoreRetirement(
                    writeBackStoppedAt: stoppedAt,
                    retiredAt: time,
                    dataThrough: min(dataThrough, stoppedAt)
                )
            }
            state.lastMismatchedLegacyChecksum = nil
            state.unfinishedImportCount = 0
            return true
        }
    }

    /// 記下切換中止當時的來源，下次啟動來源沒有改變時不再重建共用資料庫
    ///
    /// - Parameter legacyChecksum: SwiftData 的資料集 checksum，算不出來時為 `nil`
    /// - Throws: 沒有可改寫的狀態檔或寫檔失敗時丟出 `MigrationStateError`
    func recordMismatch(legacyChecksum: String?) throws(MigrationStateError) {
        try updateState { state in
            guard state.lastMismatchedLegacyChecksum != legacyChecksum else {
                return false
            }

            state.lastMismatchedLegacyChecksum = legacyChecksum
            return true
        }
    }

    /// 清除記下的來源，下一次切換來源沒有改變時也會重建共用資料庫
    ///
    /// - Throws: 沒有可改寫的狀態檔或寫檔失敗時丟出 `MigrationStateError`
    func clearMismatch() throws(MigrationStateError) {
        try recordMismatch(legacyChecksum: nil)
    }

    /// 記錄 SwiftData 已經退役，其他欄位不變；相同時不寫檔
    ///
    /// - Parameter retirement: 退役的紀錄，三個時間在同一次寫檔改變
    /// - Throws: 沒有可改寫的狀態檔或寫檔失敗時丟出 `MigrationStateError`
    func recordRetirement(_ retirement: LegacyStoreRetirement) throws(MigrationStateError) {
        try updateState { state in
            guard state.retirement != retirement else {
                return false
            }

            state.retirement = retirement
            return true
        }
    }

    /// 開始移開共用資料庫，同時記下它不再是主要來源；退役與改回以 SwiftData 為主的時間都不變
    ///
    /// 改寫成有較新的改回時間時，退役會失效，之後的啟動就會自動匯入已經過期的 SwiftData
    ///
    /// - Parameters:
    ///   - directoryName: 移開後存放的目錄名
    ///   - isConfirmed: 是否由使用者確認；沒有確認時不可以移開主要來源
    /// - Throws: 沒有確認又以共用資料庫為主時丟 `.sharedLedgerIsPrimary`，共用資料庫是使用者目前的資料；
    ///   沒有可改寫的狀態檔或寫檔失敗時丟出其他的 `MigrationStateError`
    func beginMoveAside(
        to directoryName: String,
        isConfirmed: Bool
    ) throws(MigrationStateError) {
        try updateState { state throws(MigrationStateError) in
            guard isConfirmed || state.primaryStore == .swiftData else {
                throw .sharedLedgerIsPrimary
            }

            state.pendingMoveAsideDirectoryName = directoryName
            if state.primaryStore == .shared {
                // 之前的版本以同一個欄位計算對齊，不可以擋住接下來的匯入
                state.unfinishedImportCount = 0
            }
            state.primaryStore = .swiftData
            return true
        }
    }

    /// 不再使用讀不到的狀態檔，之後視為沒有狀態檔；檔案先不動，`establish(from:)` 寫出新的狀態時才改名保留，
    /// 寫不出來時回到讀不到
    ///
    /// - Parameter retainedFileName: 原本的檔案改成的名稱
    /// - Throws: 狀態檔可以使用時丟 `.alreadyEstablished`，由較新版本寫入時丟 `.newerSchema`
    func discardUnreadableFile(
        retainingAs retainedFileName: String
    ) throws(MigrationStateError) {
        try storage.withLock { contents throws(MigrationStateError) in
            switch contents.access {
            case .established:
                throw .alreadyEstablished

            case .newerSchema(let version):
                throw .newerSchema(version: version)

            case .notEstablished:
                return

            case .unreadable:
                contents.access = .notEstablished
                contents.stateData = nil
                contents.retainedFileName = retainedFileName
            }
        }
    }

    /// 狀態檔不能用時，保留原本的檔案並寫一份新的：共用資料庫不是主要來源，接著移開它
    ///
    /// - Parameters:
    ///   - directoryName: 移開後存放的目錄名
    ///   - retainedFileName: 原本的檔案改成的名稱，沒有檔案時不使用
    /// - Throws: 狀態檔可以使用時丟 `.alreadyEstablished`，由較新版本寫入時丟 `.newerSchema`，
    ///   寫檔或改名失敗時丟 `.writeFailed`，檔案維持原狀；不能還原時丟 `.outcomeUnknown`
    func replaceUnusableState(
        movingAsideTo directoryName: String,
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
                pendingMoveAsideDirectoryName: directoryName
            )
            contents.retainedFileName = retainedFileName
            try save(state, updating: nil, in: &contents)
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

    /// 刪除之前的版本寫回時記下的序號；退役的紀錄兩邊都寫好之後才能呼叫，它的截止時間由序號決定
    ///
    /// - Throws: 狀態檔由較新版本寫入時丟 `.newerSchema`，寫檔或刪檔失敗時丟 `.writeFailed`
    func removeWriteBackRecord() throws(MigrationStateError) {
        try updateSequences { $0.clearWriteBackRecord() }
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
        if case .readable(let switchedAt, let landedAt, let retirement) = markers {
            state.switchedAt = switchedAt
            state.landedAt = landedAt
            state.retirement = retirement
        }
        return state
    }

    /// 狀態檔裡這個版本認得的欄位
    ///
    /// - Parameter state: 要寫入的狀態
    /// - Returns: 每個欄位的值，值為 `nil` 的欄位不寫入
    static func makeFields(of state: MigrationState) -> [MigrationState.CodingKeys: Any?] {
        [
            .schemaVersion: supportedSchemaVersion,
            .primaryStore: state.primaryStore.rawValue,
            .writerBuild: state.writerBuild,
            .hasUnlandedSharedData: state.hasUnlandedSharedData,
            .pendingMoveAsideDirectoryName: state.pendingMoveAsideDirectoryName,
            .switchedAt: state.switchedAt?.value,
            .landedAt: state.landedAt?.value,
            .writeBackStoppedAt: state.retirement?.writeBackStoppedAt.value,
            .legacyStoreRetiredAt: state.retirement?.retiredAt.value,
            .legacyDataThrough: state.retirement?.dataThrough.value,
            .unfinishedImportCount: state.unfinishedImportCount == 0
                ? nil : state.unfinishedImportCount,
            .lastMismatchedLegacyChecksum: state.lastMismatchedLegacyChecksum,
        ]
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

    /// 寫入狀態檔並更新記憶體的副本；不能確定檔案內容，或讀不到的原檔沒有換成新的時改為讀不到，之後以檔案實際的內容為準
    ///
    /// - Parameters:
    ///   - state: 要寫入的狀態
    ///   - original: 原本的檔案內容，沒有時為 `nil`
    ///   - contents: 記憶體的副本，其他原因的寫檔失敗時維持原狀
    /// - Throws: 寫檔失敗時丟 `.writeFailed` 或 `.outcomeUnknown`
    private func save(
        _ state: MigrationState,
        updating original: Data?,
        in contents: inout Contents
    ) throws(MigrationStateError) {
        do throws(MigrationStateError) {
            if let retainedFileName = contents.retainedFileName {
                contents.stateData = try replaceStateFile(
                    with: state,
                    retainingFileAs: retainedFileName
                )
                contents.retainedFileName = nil
            } else {
                contents.stateData = try writeStateFile(state, updating: original)
            }
            contents.access = .established(state)
        } catch {
            var isReloadNeeded = contents.retainedFileName != nil
            if case .outcomeUnknown = error {
                isReloadNeeded = true
            }
            if isReloadNeeded {
                contents.access = .unreadable
                contents.stateData = nil
                contents.retainedFileName = nil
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
        let data: Data
        do {
            data = try Self.makeFileData(updating: original, with: Self.makeFields(of: state))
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

    /// 換上新的狀態檔，讀不到的原檔改名保留
    ///
    /// 新的內容先寫在保留用的名稱，再和原檔交換名稱：交換是檔案系統的一個動作，途中終止時一定有其中一份狀態檔
    ///
    /// - Parameters:
    ///   - state: 要寫入的狀態
    ///   - fileName: 原檔改成的名稱
    /// - Returns: 寫入的檔案內容
    /// - Throws: 沒有換成時丟 `.writeFailed`，原檔維持原本的名稱；沒辦法換回來時丟 `.outcomeUnknown`
    func replaceStateFile(
        with state: MigrationState,
        retainingFileAs fileName: String
    ) throws(MigrationStateError) -> Data {
        let folderURL = stateFileURL.deletingLastPathComponent()
        let retainedURL = folderURL.appending(path: fileName)
        let data: Data
        do {
            data = try Self.makeFileData(updating: nil, with: Self.makeFields(of: state))
            try writeFile(data, retainedURL)
        } catch {
            throw .writeFailed(underlying: error as NSError)
        }

        do {
            try synchronize(retainedURL)
            try Self.exchangeFiles(retainedURL, stateFileURL)
        } catch {
            removeReplacement(at: retainedURL)
            throw .writeFailed(underlying: error as NSError)
        }

        do {
            try synchronize(folderURL)
            return data
        } catch let synchronizationError {
            do {
                try Self.exchangeFiles(stateFileURL, retainedURL)
            } catch {
                AppLogger.persistence.error("狀態檔沒有換回來：\(String(describing: error))")
                throw .outcomeUnknown(underlying: synchronizationError as NSError)
            }
            removeReplacement(at: retainedURL)
            throw .writeFailed(underlying: synchronizationError as NSError)
        }
    }

    /// 在檔案系統的一個動作內交換兩個檔案的名稱；第二個檔案不存在時只把第一個改名
    ///
    /// - Parameters:
    ///   - firstURL: 一定存在的檔案
    ///   - secondURL: 要交換的檔案
    /// - Throws: 改名失敗時丟出底層檔案錯誤，兩個檔案都維持原狀
    static func exchangeFiles(_ firstURL: URL, _ secondURL: URL) throws(any Error) {
        let result = renamex_np(
            firstURL.path(percentEncoded: false),
            secondURL.path(percentEncoded: false),
            UInt32(RENAME_SWAP)
        )
        guard result != 0 else {
            return
        }

        let code = POSIXErrorCode(rawValue: errno) ?? .EIO
        guard code == .ENOENT else {
            throw POSIXError(code)
        }
        try FileManager.default.moveItem(at: firstURL, to: secondURL)
    }

    /// 刪除沒有換上的新內容；刪不掉時只多一個不會再讀的檔案，留下紀錄
    ///
    /// - Parameter url: 新內容的位置
    func removeReplacement(at url: URL) {
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            AppLogger.persistence.error("沒有換上的狀態檔沒有刪除：\(String(describing: error))")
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

    /// 刪除序號檔並更新記憶體的副本
    ///
    /// - Parameter contents: 記憶體的副本，刪檔失敗時維持原狀
    /// - Throws: 刪檔失敗時丟 `.writeFailed`
    private func removeSequenceFile(in contents: inout Contents) throws(MigrationStateError) {
        do {
            try removeFile(sequenceFileURL)
        } catch let error as CocoaError where error.code == .fileNoSuchFile {
            // 檔案本來就不在
        } catch {
            throw .writeFailed(underlying: error as NSError)
        }
        contents.sequences = nil
        contents.sequenceData = nil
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

    /// 在鎖內改寫序號檔的欄位，沒有改變時不寫檔；每個欄位都是預設值時刪除檔案，兩者的意思相同
    ///
    /// - Parameter change: 修改序號
    /// - Throws: 狀態檔由較新版本寫入時丟 `.newerSchema`，寫檔或刪檔失敗時丟 `.writeFailed`
    func updateSequences(
        _ change: (inout MigrationSequences) -> Void
    ) throws(MigrationStateError) {
        try storage.withLock { contents throws(MigrationStateError) in
            if case .newerSchema(let version) = contents.access {
                throw .newerSchema(version: version)
            }

            let current = contents.sequences ?? MigrationSequences()
            var sequences = current
            change(&sequences)
            guard sequences != current else {
                return
            }
            guard sequences != MigrationSequences() else {
                try removeSequenceFile(in: &contents)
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
