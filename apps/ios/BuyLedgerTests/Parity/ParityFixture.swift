//
//  ParityFixture.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

/// 對照檔的內容：格式版本、主題與全部案例
struct ParityFixture<Input, Expected> {

    // MARK: - Properties

    /// 檔案格式的版本
    let formatVersion: Int

    /// 主題名稱
    let subject: String

    /// 依序排列的案例
    let cases: [Case]
}

// MARK: - Nested Types

extension ParityFixture {

    /// 一個案例的名稱、輸入與以 Swift 實作錄下的結果
    struct Case {

        /// 案例名稱
        let name: String

        /// 案例輸入
        let input: Input

        /// 錄下的結果
        let expected: Expected
    }
}

// MARK: - Decodable

extension ParityFixture: Decodable where Input: Decodable, Expected: Decodable {}

extension ParityFixture.Case: Decodable where Input: Decodable, Expected: Decodable {}

// MARK: - Encodable

extension ParityFixture: Encodable where Input: Encodable, Expected: Encodable {}

extension ParityFixture.Case: Encodable where Input: Encodable, Expected: Encodable {}
