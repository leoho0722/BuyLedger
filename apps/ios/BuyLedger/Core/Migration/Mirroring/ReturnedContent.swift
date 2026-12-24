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
    private let fields: [(name: String, json: String)]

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
}

// MARK: - Internal Method

extension ReturnedContent {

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
            fieldNames: fieldNames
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
}
