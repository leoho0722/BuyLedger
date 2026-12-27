//
//  PersistenceRecoveryService.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/28.
//

/// 將打不開、讀不出來或寫不出備份的資料庫 store 移到隔離備份目錄；`init(database:)` 建立正式實作
struct PersistenceRecoveryService: Sendable {

    // MARK: - Properties

    /// 將目前 store 檔與附屬檔 (`-wal`、`-shm`) 移到隔離備份目錄
    ///
    /// - Throws: Application Support 路徑解析失敗時丟出 `.directoryResolutionFailed`；
    ///   備份目錄建立失敗時丟出 `.directoryCreationFailed`；store 檔搬移失敗時丟出 `.fileMoveFailed`
    var quarantineStore: QuarantineStore
}

// MARK: - Init

extension PersistenceRecoveryService {

    /// 建立正式實作，委由 Database 隔離 store，位置依 Database 建立時指定的 `storeLocation`
    ///
    /// - Parameter database: 要隔離 store 的資料庫
    init(database: any BuyLedgerDatabaseProtocol) {
        self.init(
            quarantineStore: { () throws(PersistenceRecoveryError) in
                _ = try await database.quarantineStore()
            }
        )
    }
}

// MARK: - Nested Types

extension PersistenceRecoveryService {

    /// `quarantineStore` 的函式型別
    typealias QuarantineStore = @Sendable () async throws(PersistenceRecoveryError) -> Void
}
