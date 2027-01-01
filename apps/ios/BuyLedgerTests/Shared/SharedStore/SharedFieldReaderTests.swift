//
//  SharedFieldReaderTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `SharedFieldReader` 的單元測試，涵蓋讀取結果與紀錄的內容和次數
@MainActor
struct SharedFieldReaderTests {

    // MARK: - Properties

    /// 收下讀不懂的欄位紀錄
    private let faults = EventLog()

    /// 受測的讀取器，紀錄寫進 `faults`
    private let reader: SharedFieldReader

    // MARK: - Init

    /// 建立把紀錄寫進 `faults` 的讀取器
    init() {
        let faults = faults
        reader = SharedFieldReader(screenName: "報價頁", record: { faults.append($0) })
    }

    /// 驗證正規化十進位字串讀成相同的 `Decimal`，不留下紀錄
    @Test("正規化十進位字串讀成相同的數值")
    func decimal_正規化字串_讀成相同數值() {
        // Given
        let text = "-1234.5678"

        // When
        let value = reader.decimal(text, field: "itemPrice")

        // Then
        #expect(value == Decimal(literal: "-1234.5678"))
        #expect(faults.events == [])
    }

    /// 驗證沒有字串時沒有值，不當成讀不懂
    @Test("沒有字串時沒有值也沒有紀錄")
    func decimal_沒有字串_沒有值也沒有紀錄() {
        // When
        let value = reader.decimal(nil, field: "itemPrice")

        // Then
        #expect(value == nil)
        #expect(faults.events == [])
    }

    /// 驗證格式錯誤時沒有值而不是 0，紀錄只有畫面與欄位名稱，沒有原字串
    ///
    /// - Parameter text: 格式錯誤的字串
    @Test("格式錯誤時沒有值，紀錄只寫欄位名稱", arguments: ["", "1,234", "12abc", "NaN"])
    func decimal_格式錯誤_沒有值並記下欄位名稱(text: String) {
        // When
        let value = reader.decimal(text, field: "itemPrice")

        // Then
        #expect(value == nil)
        #expect(faults.events == ["報價頁的欄位讀不懂：itemPrice"])
    }

    /// 驗證同一個欄位重複讀不懂時只記一次，其他欄位各自記一次
    @Test("同一個欄位只記一次")
    func decimal_同一欄位重複讀不懂_只記一次() {
        // Given
        let fields = ["itemPrice", "itemPrice", "targetMarginPercent", "itemPrice"]

        // When
        let values = fields.map { reader.decimal("1,234", field: $0) }

        // Then
        #expect(values == [nil, nil, nil, nil])
        #expect(
            faults.events == [
                "報價頁的欄位讀不懂：itemPrice",
                "報價頁的欄位讀不懂：targetMarginPercent",
            ]
        )
    }

    /// 驗證系統認得的時區識別碼讀成同一個時區，不留下紀錄
    @Test("系統認得的時區讀成同一個時區")
    func timeZone_系統認得的時區_讀成時區() {
        // Given
        let identifier = "Asia/Taipei"

        // When
        let timeZone = reader.timeZone(identifier, field: "timeZoneId")

        // Then
        #expect(timeZone?.identifier == "Asia/Taipei")
        #expect(faults.events == [])
    }

    /// 驗證系統不認得時區識別碼時沒有值，重複讀取也只記一次，紀錄沒有識別碼
    @Test("不認得的時區沒有值，只記一次欄位名稱")
    func timeZone_重複讀取不認得的時區_沒有值且只記一次() {
        // Given
        let identifiers = ["Mars/Olympus", "Mars/Olympus"]

        // When
        let timeZones = identifiers.map { reader.timeZone($0, field: "timeZoneId") }

        // Then
        #expect(timeZones == [nil, nil])
        #expect(faults.events == ["報價頁的欄位讀不懂：timeZoneId"])
    }

    /// 驗證呼叫端自己解析的欄位也只記一次，和讀取數值時記過的欄位一起計算
    @Test("呼叫端記錄的欄位也只記一次")
    func reportUnreadable_同一欄位重複記錄_只記一次() {
        // Given
        _ = reader.decimal("1,234", field: "itemPrice")

        // When
        for field in ["status", "itemPrice", "status"] {
            reader.reportUnreadable(field)
        }

        // Then
        #expect(faults.events == ["報價頁的欄位讀不懂：itemPrice", "報價頁的欄位讀不懂：status"])
    }
}
