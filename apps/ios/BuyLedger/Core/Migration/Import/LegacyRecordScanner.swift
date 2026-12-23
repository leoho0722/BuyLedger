//
//  LegacyRecordScanner.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

/// 逐一檢查一筆紀錄的欄位，收集發現的問題
struct LegacyRecordScanner {

    // MARK: - Properties

    /// 紀錄種類
    let entity: DatasetEntity

    /// 問題裡指出這一筆紀錄的寫法
    let reference: String

    /// 到目前為止發現的問題
    private(set) var findings: [LegacyLedgerFinding] = []

    // MARK: - Init

    /// 開始檢查一筆紀錄
    ///
    /// - Parameters:
    ///   - entity: 紀錄種類
    ///   - reference: 問題裡指出這一筆紀錄的寫法
    init(entity: DatasetEntity, reference: String) {
        self.entity = entity
        self.reference = reference
    }
}

// MARK: - Nested Types

extension LegacyRecordScanner {

    /// 主檔或開團現有的名稱
    struct KnownNames {

        /// 以 Swift 的 `==` 比較的名稱
        private let names: Set<String>

        /// 名稱的位元組
        private let bytes: Set<[UInt8]>

        /// 由現有的名稱建立
        ///
        /// - Parameter names: 現有的名稱
        init(_ names: [String]) {
            self.names = Set(names)
            bytes = Set(names.map { Array($0.utf8) })
        }

        /// 檢查使用到的一個名稱
        ///
        /// - Parameter name: 使用到的名稱
        /// - Returns: 問題的種類；名稱存在或沒有填寫時為 `nil`
        func problem(with name: String) -> LegacyLedgerFinding.Code? {
            guard !name.isEmpty, !bytes.contains(Array(name.utf8)) else {
                return nil
            }
            return names.contains(name) ? .mixedUnicodeForm : .missingReference
        }
    }
}

// MARK: - Internal Method

extension LegacyRecordScanner {

    /// 檢查列舉的原始字串有沒有對應的列舉值
    ///
    /// - Parameters:
    ///   - rawValue: 保存的原始字串
    ///   - type: 列舉的型別
    ///   - field: 欄位名稱
    mutating func check<Value: RawRepresentable<String>>(
        _ rawValue: String,
        as type: Value.Type,
        field: String
    ) {
        if type.init(rawValue: rawValue) == nil {
            report(.unknownEnumValue, field: field)
        }
    }

    /// 檢查金額、費率或比例能不能寫成正規化十進位字串，再讀回相同的數值
    ///
    /// - Parameters:
    ///   - amount: 數值
    ///   - field: 欄位名稱
    mutating func check(amount: Decimal, field: String) {
        let parsed = try? CanonicalDecimal(parsing: CanonicalDecimal(amount).text) // 讀不回來就是要回報的問題
        if parsed?.value != amount {
            report(.invalidAmount, field: field)
        }
    }

    /// 檢查數量能不能存成 32 位元整數
    ///
    /// - Parameters:
    ///   - quantity: 商品數量
    ///   - field: 欄位名稱
    mutating func check(quantity: Int, field: String) {
        if Int32(exactly: quantity) == nil {
            report(.quantityOutOfRange, field: field)
        }
    }

    /// 檢查使用到的名稱存不存在，以及寫法是否相同
    ///
    /// - Parameters:
    ///   - name: 使用到的名稱
    ///   - knownNames: 現有的名稱
    ///   - field: 欄位名稱
    mutating func check(name: String, in knownNames: KnownNames, field: String) {
        if let code = knownNames.problem(with: name) {
            report(code, field: field)
        }
    }

    /// 只檢查使用到的名稱的寫法；名稱可以不存在，例如已經刪除的費用項目
    ///
    /// - Parameters:
    ///   - name: 使用到的名稱
    ///   - knownNames: 現有的名稱
    ///   - field: 欄位名稱
    mutating func check(formOf name: String, in knownNames: KnownNames, field: String) {
        if knownNames.problem(with: name) == .mixedUnicodeForm {
            report(.mixedUnicodeForm, field: field)
        }
    }
}

// MARK: - Private Method

private extension LegacyRecordScanner {

    /// 記下一個問題
    ///
    /// - Parameters:
    ///   - code: 問題的種類
    ///   - field: 欄位名稱
    mutating func report(_ code: LegacyLedgerFinding.Code, field: String) {
        findings.append(
            LegacyLedgerFinding(code: code, entity: entity, reference: reference, field: field)
        )
    }
}
