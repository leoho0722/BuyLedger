//
//  OrderDetailViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 訂單詳情顯示的值，由共用模組的訂單詳情狀態對映
struct OrderDetailViewState: SharedViewState, Equatable, Sendable {

    // MARK: - Properties

    /// 讀取訂單的結果與內容
    let content: Content

    /// 是否正在變更狀態或刪除，期間不能開始另一個寫入
    let isSaving: Bool

    /// 是否正在詢問要不要刪除
    let isConfirmingDeletion: Bool

    /// 要告知使用者的事；沒有時為 `nil`
    ///
    /// - Note: 詳情要關閉時為 `nil`，由父層依 `OrderDetailViewOutput.noticeRaised(_:)` 告知，
    ///   否則同一件事會在關閉前後各顯示一次
    let notice: OrderDetailNotice?
}

// MARK: - Init

extension OrderDetailViewState {

    /// 由共用模組的訂單詳情狀態建立
    ///
    /// - Parameters:
    ///   - state: 共用模組的訂單詳情狀態
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(_ state: SharedPresentation.orderdetail.OrderDetailState, reader: SharedFieldReader) {
        self.init(
            content: Content(state.content, reader: reader),
            isSaving: state.isSaving,
            isConfirmingDeletion: state.isConfirmingDeletion,
            notice: state.isClosing ? nil : state.notice.map { OrderDetailNotice($0) }
        )
    }
}

// MARK: - Nested Types

extension OrderDetailViewState {

    /// 讀取訂單的結果
    enum Content: Equatable, Sendable {

        /// 第一次讀取或重試中，還沒有內容
        case loading

        /// 還沒有任何內容可以顯示就失敗了
        case failed

        /// 已讀到訂單
        ///
        /// - Parameter content: 訂單的顯示內容
        case loaded(OrderDetailContent)
    }
}

extension OrderDetailViewState.Content {

    /// 由共用模組的詳情內容建立
    ///
    /// - Parameters:
    ///   - content: 共用模組的詳情內容
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(
        _ content: any SharedPresentation.orderdetail.OrderDetailContent,
        reader: SharedFieldReader
    ) {
        switch content.sealedType() {
        case .loading:
            self = .loading

        case .failed:
            self = .failed

        case .loaded(let loaded):
            self = .loaded(OrderDetailContent(loaded.value.detail, reader: reader))
        }
    }
}

// MARK: - Computed Properties

extension OrderDetailViewState {

    /// 已讀到的訂單內容；還沒讀到時為 `nil`
    var loadedContent: OrderDetailContent? {
        guard case .loaded(let content) = content else {
            return nil
        }
        return content
    }

    /// 刪除確認或通知其中一個正在呈現，或等其他畫面關閉後呈現
    var isPresentingModal: Bool {
        isConfirmingDeletion || notice != nil
    }

    /// 刪除確認的內文，帶入客戶名稱；沒有在詢問時為 `nil`
    var deletionMessage: LocalizedStringResource? {
        guard isConfirmingDeletion, let loadedContent else {
            return nil
        }
        return LocalizedStringResource(
            "orders.detail.message.deleteCannotBeUndone",
            defaultValue: "\(loadedContent.customerName)"
        )
    }

    #if DEBUG

    /// Preview 使用的固定詳情
    static var sample: OrderDetailViewState {
        makeSample(content: .loaded(.sample))
    }

    #endif
}

// MARK: - Internal Method

#if DEBUG

extension OrderDetailViewState {

    /// 建立 Preview、畫面快照與測試使用的固定內容
    ///
    /// - Parameters:
    ///   - content: 讀取訂單的結果與內容
    ///   - isSaving: 是否正在變更狀態或刪除
    ///   - isConfirmingDeletion: 是否正在詢問要不要刪除
    ///   - notice: 要告知使用者的事
    /// - Returns: 固定內容
    static func makeSample(
        content: Content = .loading,
        isSaving: Bool = false,
        isConfirmingDeletion: Bool = false,
        notice: OrderDetailNotice? = nil
    ) -> OrderDetailViewState {
        OrderDetailViewState(
            content: content,
            isSaving: isSaving,
            isConfirmingDeletion: isConfirmingDeletion,
            notice: notice
        )
    }
}

#endif
