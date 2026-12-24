//
//  ReturnedContentDifference.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 同一次寫入在兩個資料庫的結果哪裡不同；只有代碼與欄位名，可以寫進問題紀錄
struct ReturnedContentDifference: Equatable, Sendable {

    // MARK: - Properties

    /// 主要來源的結果代碼
    let primaryCode: String

    /// 第二個資料庫的結果代碼
    let secondaryCode: String

    /// 內容不同的欄位；代碼已經不同時是空的
    let fieldNames: [String]
}
