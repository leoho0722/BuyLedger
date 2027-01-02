//
//  PersistenceError.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/8/4.
//

import Foundation

/// 讀取、寫入或建立本機資料庫失敗時的錯誤，保留底層錯誤供診斷
enum PersistenceError: Error, Sendable {

    /// 讀取資料失敗
    ///
    /// - Parameter underlying: 讀取操作原本拋出的錯誤
    case fetchFailed(underlying: any Error & Sendable)

    /// 寫入資料失敗
    ///
    /// - Parameter underlying: 寫入操作原本拋出的錯誤
    case saveFailed(underlying: any Error & Sendable)

    /// 建立持久化容器失敗
    ///
    /// - Parameter underlying: 建立操作原本拋出的錯誤
    case containerCreationFailed(underlying: any Error & Sendable)
}

// MARK: - StorageFailureWrapping

extension PersistenceError: StorageFailureWrapping {

    /// 保留寫入操作原本的持久化錯誤
    ///
    /// - Parameter error: 寫入操作的持久化失敗
    /// - Returns: 傳入的持久化錯誤
    static func storage(_ error: PersistenceError) -> Self {
        error
    }
}

// MARK: - ResultCodeReporting

extension PersistenceError: ResultCodeReporting {

    /// 失敗的代碼；底層錯誤有自己的代碼時使用它
    var resultCode: String {
        switch self {
        case .fetchFailed(let underlying):
            return (underlying as? any ResultCodeReporting)?.resultCode ?? "fetchFailed"

        case .saveFailed(let underlying):
            return (underlying as? any ResultCodeReporting)?.resultCode ?? "saveFailed"

        case .containerCreationFailed(let underlying):
            return (underlying as? any ResultCodeReporting)?.resultCode
                ?? "containerCreationFailed"
        }
    }

    /// 底層錯誤是否表示寫入結果不明
    var isOutcomeUnknown: Bool {
        switch self {
        case .fetchFailed(let underlying),
            .saveFailed(let underlying),
            .containerCreationFailed(let underlying):
            return (underlying as? any ResultCodeReporting)?.isOutcomeUnknown ?? false
        }
    }
}
