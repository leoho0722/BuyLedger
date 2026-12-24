//
//  OrderError.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/26.
//

/// 訂單持久化的錯誤
enum OrderError: Error, Sendable {

    /// 建立或合併時發現相同訂單編號
    ///
    /// - Parameter id: 發生衝突的訂單編號
    case identifierCollision(id: String)

    /// 持久化基礎操作失敗
    ///
    /// - Parameter persistenceError: 持久化基礎層拋出的錯誤
    case storage(PersistenceError)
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

        case .storage(let persistenceError):
            return persistenceError.resultCode
        }
    }

    /// 是否不能確定寫入有沒有完成
    var isOutcomeUnknown: Bool {
        switch self {
        case .identifierCollision:
            return false

        case .storage(let persistenceError):
            return persistenceError.isOutcomeUnknown
        }
    }
}
