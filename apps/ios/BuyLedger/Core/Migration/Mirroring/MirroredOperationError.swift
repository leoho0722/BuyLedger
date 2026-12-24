//
//  MirroredOperationError.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 在兩個資料庫執行的操作丟出的錯誤，可以說明失敗的種類
protocol MirroredOperationError: Error {

    /// 失敗的代碼，會寫進問題紀錄，不可以含使用者輸入的內容
    var resultCode: String { get }

    /// 是否不能確定寫入有沒有完成，例如等待途中被取消
    var isOutcomeUnknown: Bool { get }
}
