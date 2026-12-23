//
//  DatasetLine.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

/// 資料集的一行，也就是一筆紀錄
struct DatasetLine {

    // MARK: - Properties

    /// 紀錄種類
    let entity: DatasetEntity

    /// 訂單與開團是編號，主檔是名稱，行事曆提醒是 `<開團編號>/<事件識別碼>`
    let key: String

    /// 依固定順序的欄位
    let fields: KeyValuePairs<String, DatasetValue>
}

// MARK: - Computed Properties

extension DatasetLine {

    /// 這一行的 JSON，不含換行
    var text: String {
        DatasetValue.fields(fields).json
    }
}
