//
//  OrderError.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/26.
//

/// 訂單持久化的錯誤
///
/// SwiftData 的寫入不比對目前保存的內容，不會丟出 `.conflict`、`.statusConflict` 與 `.mergeSourcesChanged`
enum OrderError: Error, Sendable {

    /// 建立或合併時發現相同訂單編號
    ///
    /// - Parameter id: 發生衝突的訂單編號
    case identifierCollision(id: String)

    /// 編輯前讀到的訂單和目前保存的內容不同，沒有寫入
    ///
    /// - Parameter current: 目前保存的訂單，不含照片；已經刪除時為 `nil`
    case conflict(current: LedgerOrder?)

    /// 有訂單在畫面不知情時被合併，整批都沒有寫入
    ///
    /// - Parameter current: 要更新的訂單目前保存的內容，不含照片，也不含已不存在的訂單
    case statusConflict(current: [LedgerOrder])

    /// 計算合併結果之後有來源訂單改過或刪除，沒有寫入
    ///
    /// - Parameter current: 還存在的來源訂單目前保存的內容，不含照片
    case mergeSourcesChanged(current: [LedgerOrder])

    /// 持久化基礎操作失敗
    ///
    /// - Parameter persistenceError: 持久化基礎層拋出的錯誤
    case storage(PersistenceError)
}

// MARK: - Internal Method

extension OrderError {

    /// 執行只會丟出持久層錯誤的操作，把錯誤包成 `.storage(_:)`
    ///
    /// - Parameter operation: 讀寫資料庫的操作
    /// - Returns: 操作的結果
    /// - Throws: 操作失敗時丟出 `.storage(_:)`
    static func mapStorage<Value>(
        _ operation: () async throws(PersistenceError) -> Value
    ) async throws(OrderError) -> Value {
        do {
            return try await operation()
        } catch {
            throw .storage(error)
        }
    }
}

// MARK: - StorageFailureWrapping

extension OrderError: StorageFailureWrapping {}

// MARK: - MirroredOperationError

extension OrderError: MirroredOperationError {

    /// 失敗的代碼，不含訂單編號
    var resultCode: String {
        switch self {
        case .identifierCollision:
            return "identifierCollision"

        case .conflict:
            return "orderConflict"

        case .statusConflict:
            return "orderStatusConflict"

        case .mergeSourcesChanged:
            return "mergeSourcesChanged"

        case .storage(let persistenceError):
            return persistenceError.resultCode
        }
    }

    /// 是否不能確定寫入有沒有完成
    var isOutcomeUnknown: Bool {
        switch self {
        case .identifierCollision, .conflict, .statusConflict, .mergeSourcesChanged:
            return false

        case .storage(let persistenceError):
            return persistenceError.isOutcomeUnknown
        }
    }
}
