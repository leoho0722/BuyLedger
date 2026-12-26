//
//  SharedFieldReader.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import OSLog

/// 讀取共用狀態以字串交出的值；讀不懂時沒有值，並記一筆只寫欄位名稱的 fault
///
/// 每個 Store 使用一個；同一個欄位只記一次，否則每次按鍵重新對映都會再記一筆
@MainActor
final class SharedFieldReader {

    // MARK: - Properties

    /// 紀錄裡的畫面名稱
    private let screenName: String

    /// 寫下一筆紀錄
    private let record: Record

    /// 已經記過的欄位
    private var recordedFields: Set<String> = []

    // MARK: - Init

    /// 指定畫面名稱與寫下紀錄的方式
    ///
    /// - Parameters:
    ///   - screenName: 紀錄裡的畫面名稱
    ///   - record: 寫下一筆紀錄，預設寫進 `AppLogger.sharedStore`
    init(
        screenName: String,
        record: @escaping Record = { AppLogger.sharedStore.fault("\($0, privacy: .public)") }
    ) {
        self.screenName = screenName
        self.record = record
    }
}

// MARK: - Nested Types

extension SharedFieldReader {

    /// 寫下一筆紀錄
    ///
    /// - Parameter message: 要寫下的內容，不含使用者資料
    typealias Record = @Sendable (_ message: String) -> Void
}

// MARK: - Internal Method

extension SharedFieldReader {

    /// 讀取一個數值，沒有字串時不記錄
    ///
    /// - Parameters:
    ///   - text: 正規化十進位字串，共用狀態沒有值時為 `nil`
    ///   - field: 紀錄裡的欄位名稱
    /// - Returns: 數值；沒有字串或格式錯誤時為 `nil`
    func decimal(_ text: String?, field: String) -> Decimal? {
        guard let text else {
            return nil
        }
        do throws(CanonicalDecimalError) {
            return try CanonicalDecimal(parsing: text).value
        } catch {
            // 錯誤帶有原字串，只寫欄位名稱，不把金額寫進紀錄
            reportUnreadable(field)
            return nil
        }
    }

    /// 讀取一個時區
    ///
    /// - Parameters:
    ///   - identifier: 時區識別碼
    ///   - field: 紀錄裡的欄位名稱
    /// - Returns: 時區；系統不認得時為 `nil`
    func timeZone(_ identifier: String, field: String) -> TimeZone? {
        guard let timeZone = TimeZone(identifier: identifier) else {
            reportUnreadable(field)
            return nil
        }
        return timeZone
    }

    /// 記下讀不懂的欄位，不寫內容；由呼叫端自己解析的型別也以此記錄
    ///
    /// - Parameter field: 紀錄裡的欄位名稱
    func reportUnreadable(_ field: String) {
        guard recordedFields.insert(field).inserted else {
            return
        }
        record("\(screenName)的欄位讀不懂：\(field)")
    }
}
