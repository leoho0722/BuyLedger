//
//  LegacyStore.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import SwiftData
import Synchronization

/// 切換之前使用的 SwiftData 資料庫；需要匯入時才開啟，一次啟動最多開啟一次
///
/// 同一個檔案同時有兩個容器時資料會不一致，所以每次啟動只建立一個，並由它保管開啟後的資料庫
final class LegacyStore: Sendable {

    // MARK: - Properties

    /// 資料庫檔案的位置；資料只在記憶體時為 `nil`
    let fileURL: URL?

    /// 開啟資料庫的方式，只會呼叫一次
    private let openStore: OpenStore

    /// 開啟的結果，還沒有開啟時為 `nil`
    private let opening = Mutex<Opening?>(nil)

    // MARK: - Init

    /// 指定資料庫檔案的位置與開啟的方式，建立時不開啟
    ///
    /// - Parameters:
    ///   - fileURL: 資料庫檔案的位置，匯入前依它檢查剩餘空間並寫冷備份
    ///   - openStore: 開啟資料庫的方式
    init(fileURL: URL, openStore: @escaping OpenStore) {
        self.fileURL = fileURL
        self.openStore = openStore
    }

#if DEBUG
    /// 指定資料庫檔案的位置或只用記憶體的資料，建立時不開啟
    ///
    /// - Parameters:
    ///   - debugFileURL: 資料庫檔案的位置；`nil` 代表資料只在記憶體，沒有檔案可以備份
    ///   - openStore: 開啟資料庫的方式
    /// - Note: 只在偵錯版存在；正式版只能指定檔案位置，才不會漏掉冷備份
    init(debugFileURL: URL?, openStore: @escaping OpenStore) {
        fileURL = debugFileURL
        self.openStore = openStore
    }
#endif
}

// MARK: - Nested Types

extension LegacyStore {

    /// 開啟資料庫的方式
    typealias OpenStore = @Sendable () -> Opening

    /// 開啟資料庫的結果
    struct Opening: Sendable {

        /// 開啟的資料庫；打不開時是空的替代資料庫，仍可以用它搬移檔案
        let database: any BuyLedgerDatabaseProtocol

        /// 是否正常開啟
        let isAvailable: Bool
    }
}

// MARK: - Computed Properties

extension LegacyStore {

    /// 目前的狀況，讀取時不會開啟資料庫；檔案在不在只看檔案系統
    var access: LegacyStoreAccess {
        if let opening = opening.withLock({ $0 }) {
            return opening.isAvailable ? .opened : .unopenable
        }
        return hasStore ? .notOpened : .missing
    }

    /// 裝置上有沒有資料庫，和打不打得開無關
    var hasStore: Bool {
        guard let fileURL else {
            // 只在記憶體的資料沒有檔案可查，視為裝置上有資料庫
            return true
        }
        return FileManager.default.fileExists(atPath: fileURL.path(percentEncoded: false))
    }
}

// MARK: - Internal Method

extension LegacyStore {

    /// 開啟資料庫，已經開啟過時直接回傳之前的結果
    ///
    /// - Returns: 開啟之後的狀況
    @discardableResult
    func open() -> LegacyStoreAccess {
        openIfNeeded().isAvailable ? .opened : .unopenable
    }
}

// MARK: - BuyLedgerDatabaseProtocol

extension LegacyStore: BuyLedgerDatabaseProtocol {

    /// 以開啟的資料庫執行讀取主體；要先呼叫 `open()`
    ///
    /// - Parameter body: 以新建的 `ModelContext` 執行的讀取操作
    /// - Returns: 讀取操作的領域資料
    /// - Throws: 讀取主體定義的 `Failure`
    func read<Value: Sendable, Failure: Error>(
        _ body: @Sendable (ModelContext) throws(Failure) -> Value
    ) async throws(Failure) -> Value {
        try await openedDatabase.read(body)
    }

    /// 以開啟的資料庫執行寫入主體並保存變更；要先呼叫 `open()`
    ///
    /// - Parameter body: 以新建的 `ModelContext` 執行的寫入操作
    /// - Returns: 寫入操作的領域資料
    /// - Throws: 寫入主體定義的 `Failure`；儲存失敗時丟出 `Failure.storage(.saveFailed(underlying:))`
    func write<Value: Sendable, Failure: StorageFailureWrapping>(
        _ body: @Sendable (ModelContext) throws(Failure) -> Value
    ) async throws(Failure) -> Value {
        try await openedDatabase.write(body)
    }

    /// 把資料庫檔案移到備份目錄，之後要重新啟動
    ///
    /// - Returns: 實際建立的備份目錄；記憶體資料庫或沒有可搬移的資料庫檔時回傳 `nil`
    /// - Throws: 解析目錄、建立備份目錄或搬移檔案失敗時丟出 `PersistenceRecoveryError`
    func quarantineStore() async throws(PersistenceRecoveryError) -> URL? {
        try await openIfNeeded().database.quarantineStore()
    }
}

// MARK: - Private Method

private extension LegacyStore {

    /// 讀寫使用的資料庫；沒有先開啟代表呼叫端略過了啟動判斷，偵錯版會立刻中止
    var openedDatabase: any BuyLedgerDatabaseProtocol {
        assert(opening.withLock { $0 != nil }, "讀寫 SwiftData 之前要先開啟它")
        return openIfNeeded().database
    }

    /// 取得開啟的結果，還沒有開啟時在鎖內開啟，同時要求的呼叫者才會拿到同一個
    ///
    /// - Returns: 開啟的結果
    func openIfNeeded() -> Opening {
        opening.withLock { opening in
            if let opening {
                return opening
            }
            let result = openStore()
            opening = result
            return result
        }
    }
}
