//
//  OrdersPresentationQueue.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/9.
//

import ComposableArchitecture

/// 管理三種 sheet、合併轉場與一次性通知的先後，關閉動畫結束才呈現通知
struct OrdersPresentationQueue: Equatable {

    // MARK: - Properties

    /// 從 sheet 清空到關閉回呼之間是否仍在關閉動畫中
    var isFormClosing = false

    /// 候選 sheet 完成後是否仍在等待合併確認表單，通知不得搶先呈現
    var isAwaitingMergeConfirmation = false

    /// 目的地開啟、sheet 關閉或合併轉場中到達的最新通知
    var pendingNotice: AlertState<OrdersPresentationFeature.Destination.Alert>?

    /// 500ms 已到但候選 sheet 尚未關好時，等待關閉回呼的確認表單
    var pendingMergeConfirmation: OrdersPresentationFeature.Destination.State?
}

// MARK: - Internal Method

extension OrdersPresentationQueue {

    /// 依目前的目的地與通知狀態，丟棄、暫存或呈現新通知
    ///
    /// - Parameters:
    ///   - notice: 要呈現的通知
    ///   - destination: 容器目前的目的地
    ///   - presentedNotice: 正在呈現的通知
    mutating func present(
        _ notice: AlertState<OrdersPresentationFeature.Destination.Alert>,
        while destination: OrdersPresentationFeature.Destination.State?,
        into presentedNotice: inout AlertState<OrdersPresentationFeature.Destination.Alert>?
    ) {
        guard presentedNotice == nil else {
            return
        }
        if isFormClosing || isAwaitingMergeConfirmation || destination != nil {
            pendingNotice = notice
        } else {
            presentedNotice = notice
        }
    }

    /// 收到 dismiss 時，以清空前的目的地判斷是否需要等待 sheet 關閉回呼
    ///
    /// - Parameter destination: 尚未清空的目的地
    mutating func markFormClosing(
        dismissing destination: OrdersPresentationFeature.Destination.State?
    ) {
        switch destination {
        case .edit?, .merge?, .aiSummary?:
            beginFormClosing()
        case .alert?, nil:
            break
        }
    }

    /// 候選 sheet 完成時保留確認表單的呈現優先權
    mutating func beginMergeTransition() {
        beginFormClosing()
        isAwaitingMergeConfirmation = true
    }

    /// 容器主動清空 sheet 時標記關閉動畫開始
    mutating func beginFormClosing() {
        isFormClosing = true
    }

    /// 500ms 完成後呈現合併確認表單，關閉動畫尚未結束時繼續等待
    ///
    /// - Parameters:
    ///   - confirmation: 已建立的合併確認表單
    ///   - destination: 容器目前的目的地
    mutating func presentMergeConfirmation(
        _ confirmation: OrdersPresentationFeature.Destination.State,
        in destination: inout OrdersPresentationFeature.Destination.State?
    ) {
        if isFormClosing {
            pendingMergeConfirmation = confirmation
        } else {
            isAwaitingMergeConfirmation = false
            destination = confirmation
        }
    }

    /// sheet 關好後先呈現已就緒的合併確認表單，其次才取出暫存通知
    ///
    /// - Parameters:
    ///   - destination: 容器目前的目的地
    ///   - presentedNotice: 正在呈現的通知
    mutating func finishFormClosing(
        into destination: inout OrdersPresentationFeature.Destination.State?,
        presenting presentedNotice: inout AlertState<OrdersPresentationFeature.Destination.Alert>?
    ) {
        isFormClosing = false
        if let pendingMergeConfirmation {
            destination = pendingMergeConfirmation
            self.pendingMergeConfirmation = nil
            isAwaitingMergeConfirmation = false
            return
        }
        presentPendingNotice(while: destination, into: &presentedNotice)
    }

    /// 目的地與通知已清空且沒有轉場時，釋出暫存通知
    ///
    /// - Parameters:
    ///   - destination: 容器目前的目的地
    ///   - presentedNotice: 正在呈現的通知
    mutating func presentPendingNotice(
        while destination: OrdersPresentationFeature.Destination.State?,
        into presentedNotice: inout AlertState<OrdersPresentationFeature.Destination.Alert>?
    ) {
        guard !isFormClosing,
              !isAwaitingMergeConfirmation,
              destination == nil,
              presentedNotice == nil,
              let pendingNotice else {
            return
        }
        presentedNotice = pendingNotice
        self.pendingNotice = nil
    }
}
