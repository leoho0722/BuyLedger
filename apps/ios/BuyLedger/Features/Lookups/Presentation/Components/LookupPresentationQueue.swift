//
//  LookupPresentationQueue.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/17.
//

import Foundation

/// 管理畫面一次性失敗通知的呈現次序：表單關閉中或目的地開啟時到達的通知先暫存
///
/// - Note: sheet 關閉動畫期間設進通知狀態會被系統丟棄，所以要等關閉回呼才呈現
/// - Note: 方法只回傳該不該呈現哪一則通知，由呼叫端寫入自己的通知狀態，避免同時存取整個 State
struct LookupPresentationQueue: Equatable {

    // MARK: - Properties

    /// 表單是否已送出並正在關閉，從收到儲存意圖到 sheet 關閉動畫結束為止
    var isFormSheetDismissing = false

    /// 表單關閉或目的地開啟期間到達的寫入失敗通知；沒有時為 `nil`
    var pendingNotice: LookupWriteFailure?
}

// MARK: - Internal Method

extension LookupPresentationQueue {

    /// 標記表單已送出並開始關閉
    mutating func beginFormSheetDismissing() {
        isFormSheetDismissing = true
    }

    /// 處理一則寫入失敗；表單關閉中或目的地開啟時暫存，否則交回呼叫端立即呈現
    ///
    /// - Parameters:
    ///   - failure: 失敗的主檔操作
    ///   - hasDestination: 目前是否有目的地呈現中
    /// - Returns: 可以立即呈現的失敗，已暫存時為 `nil`
    mutating func present(
        _ failure: LookupWriteFailure,
        hasDestination: Bool
    ) -> LookupWriteFailure? {
        guard isFormSheetDismissing || hasDestination else {
            return failure
        }
        pendingNotice = failure
        return nil
    }

    /// 表單關閉動畫結束後清除關閉旗標，取出暫存的通知
    ///
    /// - Returns: 要接著呈現的暫存通知，沒有時為 `nil`
    mutating func finishFormSheetDismissing() -> LookupWriteFailure? {
        isFormSheetDismissing = false
        return takePendingNotice()
    }

    /// 目的地已清空且表單不在關閉中時，取出暫存的通知
    ///
    /// - Parameter hasDestination: 目前是否仍有目的地呈現中
    /// - Returns: 要呈現的暫存通知，條件不符或沒有暫存時為 `nil`
    mutating func releasePendingNotice(hasDestination: Bool) -> LookupWriteFailure? {
        guard !hasDestination, !isFormSheetDismissing else {
            return nil
        }
        return takePendingNotice()
    }
}

// MARK: - Private Method

private extension LookupPresentationQueue {

    /// 取出並清除暫存的通知
    ///
    /// - Returns: 暫存的通知，沒有時為 `nil`
    mutating func takePendingNotice() -> LookupWriteFailure? {
        let notice = pendingNotice
        pendingNotice = nil
        return notice
    }
}
