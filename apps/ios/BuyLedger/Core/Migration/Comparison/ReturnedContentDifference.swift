//
//  ReturnedContentDifference.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 同一次讀取在兩個資料庫的結果哪裡不同；只有代碼與欄位名，可以寫進問題紀錄
struct ReturnedContentDifference: Equatable, Sendable {

    // MARK: - Properties

    /// SwiftData 的結果代碼
    let legacyCode: String

    /// 共用資料庫的結果代碼
    let sharedCode: String

    /// 內容不同的欄位；代碼已經不同時是空的
    let fieldNames: [String]

    /// 只有一邊交回的紀錄；不列出主檔，它們的鍵是使用者輸入的名稱
    var unmatchedRecords: [Record] = []
}

// MARK: - Nested Types

extension ReturnedContentDifference {

    /// 一筆紀錄的種類與編號
    struct Record: Hashable, Sendable {

        /// 紀錄種類
        let entity: DatasetEntity

        /// 紀錄的編號
        let id: LedgerDifference.Key
    }

    /// 問題紀錄保存的說明，由 `detail(of:)` 組出，或只有操作名稱
    struct RecordedDetail {

        /// 說明的文字
        let text: String

        /// 操作名稱，有不同的欄位時接著列出欄位名稱；兩邊的結果代碼只留在紀錄裡
        var names: String {
            let parts = text.split(separator: " ")
            let fieldNames = parts
                .first { $0.hasPrefix("fields=") }?
                .dropFirst("fields=".count)
                .split(separator: ",")
                .joined(separator: ", ")
            return [parts.first.map(String.init), fieldNames]
                .compactMap(\.self)
                .filter { !$0.isEmpty }
                .joined(separator: " · ")
        }
    }
}

// MARK: - Internal Method

extension ReturnedContentDifference {

    /// 寫進問題紀錄的說明
    ///
    /// - Parameter operationName: 操作名稱
    /// - Returns: 操作名稱、兩邊的結果代碼與不同的欄位名稱
    func detail(of operationName: String) -> String {
        "\(operationName) source=\(legacyCode) shared=\(sharedCode) "
            + "fields=\(fieldNames.joined(separator: ","))"
    }
}
