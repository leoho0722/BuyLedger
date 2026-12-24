//
//  MigrationStateError.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

/// 讀寫遷移狀態時發生的錯誤
enum MigrationStateError: Error, Sendable {

    /// 狀態檔由較新版本的 App 寫入，不可改寫
    ///
    /// - Parameter version: 狀態檔的格式版本
    case newerSchema(version: Int)

    /// 沒有可用的狀態檔
    case notEstablished

    /// 狀態檔可以使用，不可以另外寫一份
    case alreadyEstablished

    /// 狀態檔存在但讀不到
    ///
    /// - Parameter underlying: 讀取時原本拋出的錯誤
    case readFailed(underlying: any Error & Sendable)

    /// 寫入檔案失敗
    ///
    /// - Parameter underlying: 寫入時原本拋出的錯誤
    case writeFailed(underlying: any Error & Sendable)
}
