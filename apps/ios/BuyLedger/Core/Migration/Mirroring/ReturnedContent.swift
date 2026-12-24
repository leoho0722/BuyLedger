//
//  ReturnedContent.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 一次寫入交回的內容，用來比較兩個資料庫的結果
///
/// 逐位元組比較文字：Swift 的字串比較會把不同的 Unicode 寫法視為相同，每次讀出都不同的識別碼也不能放進來
struct ReturnedContent: Sendable {

    // MARK: - Properties

    /// 結果的代碼，會寫進問題紀錄
    let resultCode: String

    /// 依固定順序的欄位；名稱會寫進問題紀錄，內容不會
    private var fields: [(name: String, json: String)]

    /// 交回的紀錄，用來找出只有一邊有的；不含主檔
    private var records: [ReturnedContentDifference.Record] = []

    // MARK: - Init

    /// 建立一次結果
    ///
    /// - Parameters:
    ///   - resultCode: 結果的代碼，預設是成功
    ///   - fields: 交回的欄位，沒有內容時是空的
    init(
        resultCode: String = "succeeded",
        fields: KeyValuePairs<String, DatasetValue> = [:]
    ) {
        self.resultCode = resultCode
        self.fields = fields.map { ($0.key, $0.value.json) }
    }

    /// 以多筆同一種紀錄建立一次成功的結果，每個欄位依序收集各筆的值，只有順序不同也算不同
    ///
    /// - Parameter records: 依交回順序的紀錄
    init(records: [DatasetLine]) {
        resultCode = "succeeded"
        let names = records.first?.fields.map(\.key) ?? []
        fields = names.indices.map { index in
            let values = records.map { $0.fields[index].value }
            return (names[index], DatasetValue.list(values).json)
        }
        self.records = records.filter(\.entity.hasIdentifier).map { record in
            ReturnedContentDifference.Record(
                entity: record.entity,
                id: LedgerDifference.Key(record.key)
            )
        }
    }

    /// 以多筆訂單建立一次成功的結果，不含照片
    ///
    /// - Parameter orders: 依交回順序的訂單
    init(orders: [LedgerOrder]) {
        self.init(records: orders.map { DatasetLine(LegacyOrder(OrderRecord(order: $0))) })
    }
}

// MARK: - Internal Method

extension ReturnedContent {

    /// 接上另一份內容的欄位，結果的代碼不變
    ///
    /// - Parameters:
    ///   - other: 要接上的內容
    ///   - prefix: 加在它每個欄位名稱前面的文字
    /// - Returns: 接上之後的內容
    func appending(_ other: Self, prefix: String = "") -> Self {
        var content = self
        content.fields += other.fields.map { ("\(prefix)\($0.name)", $0.json) }
        content.records += other.records
        return content
    }

    /// 找出和第二個資料庫的結果哪裡不同
    ///
    /// - Parameter secondary: 第二個資料庫的結果
    /// - Returns: 不同的地方，完全相同時為 `nil`
    func difference(from secondary: Self) -> ReturnedContentDifference? {
        guard resultCode == secondary.resultCode else {
            return ReturnedContentDifference(
                primaryCode: resultCode,
                secondaryCode: secondary.resultCode,
                fieldNames: []
            )
        }

        let fieldNames = differingFieldNames(from: secondary)
        guard !fieldNames.isEmpty else {
            return nil
        }
        return ReturnedContentDifference(
            primaryCode: resultCode,
            secondaryCode: secondary.resultCode,
            fieldNames: fieldNames,
            unmatchedRecords: unmatchedRecords(from: secondary)
        )
    }
}

// MARK: - Private Method

private extension ReturnedContent {

    /// 找出內容不同或只有一邊有的欄位
    ///
    /// - Parameter other: 另一次結果
    /// - Returns: 欄位名，依兩邊出現的順序
    func differingFieldNames(from other: Self) -> [String] {
        let differingNames = fields.filter { field in
            guard let otherField = other.fields.first(where: { $0.name == field.name }) else {
                return true
            }
            return !field.json.utf8.elementsEqual(otherField.json.utf8)
        }
        let addedNames = other.fields.filter { otherField in
            !fields.contains { $0.name == otherField.name }
        }
        return (differingNames + addedNames).map(\.name)
    }

    /// 找出只有一邊交回的紀錄
    ///
    /// - Parameter other: 另一次結果
    /// - Returns: 不重複的紀錄，依兩邊出現的順序
    func unmatchedRecords(from other: Self) -> [ReturnedContentDifference.Record] {
        let ownRecords = Set(records)
        let otherRecords = Set(other.records)
        let unmatchedRecords = records.filter { !otherRecords.contains($0) }
            + other.records.filter { !ownRecords.contains($0) }
        var seenRecords: Set<ReturnedContentDifference.Record> = []
        return unmatchedRecords.filter { seenRecords.insert($0).inserted }
    }
}
