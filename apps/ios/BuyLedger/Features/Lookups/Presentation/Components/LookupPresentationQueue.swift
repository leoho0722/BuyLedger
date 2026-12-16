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

    /// 表單是否正在關閉，從送出或取消表單到 sheet 關閉動畫結束為止
    var isFormSheetDismissing = false

    /// 表單關閉或目的地開啟期間到達的一次性通知；沒有時為 `nil`
    var pendingNotice: LookupNotice?
}

// MARK: - Internal Method

extension LookupPresentationQueue {

    /// 標記表單已因送出或取消而開始關閉
    mutating func beginFormSheetDismissing() {
        isFormSheetDismissing = true
    }

    /// 處理一次性通知，依顯示狀態丟棄、暫存或交回呼叫端立即呈現
    ///
    /// - Parameters:
    ///   - notice: 要呈現的通知
    ///   - hasDestination: 目前是否有目的地呈現中
    ///   - hasPresentedNotice: 是否已有通知顯示中
    /// - Returns: 可以立即呈現的通知，暫存或丟棄時為 `nil`
    mutating func present(
        _ notice: LookupNotice,
        hasDestination: Bool,
        hasPresentedNotice: Bool
    ) -> LookupNotice? {
        guard !hasPresentedNotice else {
            return nil
        }
        guard isFormSheetDismissing || hasDestination else {
            return notice
        }
        pendingNotice = notice
        return nil
    }

    /// 表單關閉動畫結束後清除關閉旗標，在沒有新目的地時取出暫存的通知
    ///
    /// - Parameters:
    ///   - hasDestination: 是否已開啟另一個目的地
    ///   - hasPresentedNotice: 是否已有通知顯示中
    /// - Returns: 可以接著呈現的暫存通知，沒有時為 `nil`
    mutating func finishFormSheetDismissing(
        hasDestination: Bool,
        hasPresentedNotice: Bool
    ) -> LookupNotice? {
        isFormSheetDismissing = false
        return releasePendingNotice(
            hasDestination: hasDestination,
            hasPresentedNotice: hasPresentedNotice
        )
    }

    /// 目的地與通知均未呈現且表單不在關閉中時，取出暫存通知
    ///
    /// - Parameters:
    ///   - hasDestination: 目前是否仍有目的地呈現中
    ///   - hasPresentedNotice: 是否已有通知顯示中
    /// - Returns: 要呈現的暫存通知，條件不符或沒有暫存時為 `nil`
    mutating func releasePendingNotice(
        hasDestination: Bool,
        hasPresentedNotice: Bool
    ) -> LookupNotice? {
        guard !hasDestination, !isFormSheetDismissing, !hasPresentedNotice else {
            return nil
        }
        let notice = pendingNotice
        pendingNotice = nil
        return notice
    }
}
