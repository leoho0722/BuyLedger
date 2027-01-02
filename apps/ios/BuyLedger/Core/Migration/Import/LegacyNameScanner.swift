//
//  LegacyNameScanner.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 比較同一種紀錄的名稱，找出重複或只有寫法不同的名稱
///
/// - Note: 完全相同以位元組判斷；Swift 的 `==` 會把不同 Unicode 寫法的同一個字當成相同
struct LegacyNameScanner {

    // MARK: - Properties

    /// 紀錄種類
    let entity: DatasetEntity

    /// 名稱所在的欄位
    let field: String

    /// 每一筆紀錄的名稱
    let records: [Record]
}

// MARK: - Nested Types

extension LegacyNameScanner {

    /// 一筆紀錄的名稱
    struct Record {

        /// 名稱
        let name: String

        /// 問題裡指出這一筆紀錄的寫法
        let reference: String
    }
}

// MARK: - Internal Method

extension LegacyNameScanner {

    /// 找出不同的紀錄使用完全相同的名稱
    ///
    /// - Parameter code: 這種重複的問題種類
    /// - Returns: 每一組重複的名稱一個問題
    func duplicates(code: LegacyLedgerFinding.Code) -> [LegacyLedgerFinding] {
        groups { Array($0.name.utf8) }
            .filter { Set($0.map(\.reference)).count > 1 }
            .map { finding(code, $0) }
    }

    /// 找出只有大小寫不同的名稱
    ///
    /// - Returns: 每一組名稱一個問題
    func caseOnlyDifferences() -> [LegacyLedgerFinding] {
        groups { $0.name.lowercased() }
            .filter { Set($0.map(\.name)).count > 1 }
            .map { finding(.caseOnlyNameDifference, $0) }
    }

    /// 找出同一個名稱的不同 Unicode 寫法，每一種寫法只列出第一筆紀錄
    ///
    /// - Returns: 每一個名稱一個問題
    func mixedForms() -> [LegacyLedgerFinding] {
        groups { $0.name }
            .map { group in
                var forms: Set<[UInt8]> = []
                return group.filter { forms.insert(Array($0.name.utf8)).inserted }
            }
            .filter { $0.count > 1 }
            .map { finding(.mixedUnicodeForm, $0) }
    }
}

// MARK: - Private Method

private extension LegacyNameScanner {

    /// 把紀錄分組，組與組內都維持原本的順序
    ///
    /// - Parameter key: 取得分組依據的函式
    /// - Returns: 每一組的紀錄
    func groups<Key: Hashable>(by key: (Record) -> Key) -> [[Record]] {
        Dictionary(grouping: records.enumerated()) { key($0.element) }
            .values
            .sorted { lhs, rhs in
                lhs[0].offset < rhs[0].offset
            }
            .map { $0.map(\.element) }
    }

    /// 把一組紀錄寫成一個問題
    ///
    /// - Parameters:
    ///   - code: 問題的種類
    ///   - group: 有問題的紀錄
    /// - Returns: 列出每一筆紀錄的問題，不含名稱
    func finding(_ code: LegacyLedgerFinding.Code, _ group: [Record]) -> LegacyLedgerFinding {
        LegacyLedgerFinding(
            code: code,
            entity: entity,
            reference: group.map(\.reference).joined(separator: ", "),
            field: field
        )
    }
}
