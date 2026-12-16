//
//  OrdersCascadeRequest.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/19.
//

/// 父層在開團或主檔交易完成後要求套用的訂單調整
enum OrdersCascadeRequest: Equatable, Sendable {

    /// 移除已刪除的開團歸屬
    ///
    /// - Parameter name: 已刪除的開團名稱
    case campaignDeleted(String)

    /// 替換開團歸屬中的名稱
    ///
    /// - Parameters:
    ///   - from: 原開團名稱
    ///   - to: 新開團名稱
    case campaignRenamed(from: String, to: String)

    /// 替換指定種類的主檔引用
    ///
    /// - Parameters:
    ///   - kind: 已改名的主檔種類
    ///   - rename: 原名稱與新名稱
    case lookupItemRenamed(kind: LookupKind, rename: LookupItemRename)
}
