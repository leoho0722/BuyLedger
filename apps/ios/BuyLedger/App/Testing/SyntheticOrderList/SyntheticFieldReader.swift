//
//  SyntheticFieldReader.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import OSLog

#if DEBUG

/// 讀取共用模組以字串交出的值；讀不懂時回傳 `nil` 並記一筆只寫欄位名稱的 fault
///
/// 同一個欄位只記一次，否則每次按鍵重新對映都會再記一筆
@MainActor
final class SyntheticFieldReader {

    // MARK: - Properties

    /// 寫下一筆紀錄
    private let record: Record

    /// 已經記過的欄位
    private var recordedFields: Set<String> = []

    // MARK: - Init

    /// 指定寫下紀錄的方式
    ///
    /// - Parameter record: 寫下一筆紀錄，預設寫進 `AppLogger.sharedStore`
    init(
        record: @escaping Record = { AppLogger.sharedStore.fault("\($0, privacy: .public)") }
    ) {
        self.record = record
    }
}

// MARK: - Nested Types

extension SyntheticFieldReader {

    /// 寫下一筆紀錄
    ///
    /// - Parameter message: 要寫下的內容，不含使用者資料
    typealias Record = @Sendable (_ message: String) -> Void
}

// MARK: - Internal Method

extension SyntheticFieldReader {

    /// 讀取金額並立即換算
    ///
    /// - Parameters:
    ///   - text: 正規化十進位字串
    ///   - field: 記錄用的欄位名稱
    /// - Returns: 金額；格式錯誤時為 `nil`
    func decimal(_ text: String, field: String) -> Decimal? {
        do {
            return try CanonicalDecimal(parsing: text).value
        } catch {
            reportUnreadable(field)
            return nil
        }
    }

    /// 讀取訂單狀態
    ///
    /// - Parameters:
    ///   - rawValue: 訂單狀態的保存值
    ///   - field: 記錄用的欄位名稱
    /// - Returns: 訂單狀態；讀不懂時為 `nil`
    func status(_ rawValue: String, field: String) -> OrderStatus? {
        guard let status = OrderStatus(rawValue: rawValue) else {
            reportUnreadable(field)
            return nil
        }
        return status
    }

    /// 記下讀不懂的欄位，不寫內容
    ///
    /// - Parameter field: 欄位名稱
    func reportUnreadable(_ field: String) {
        guard recordedFields.insert(field).inserted else {
            return
        }
        record("共用狀態的 \(field) 讀不懂")
    }
}

#endif
