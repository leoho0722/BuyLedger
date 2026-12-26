//
//  OrderMergeViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 合併流程顯示的值，由共用模組的合併狀態對映
struct OrderMergeViewState: SharedViewState, Equatable, Sendable {

    // MARK: - Properties

    /// 讀取候選訂單的結果與內容
    let content: Content

    /// 搜尋框的文字，原樣保存
    let searchText: String

    /// 目前的步驟
    let step: Step

    /// 要告知使用者的事；沒有時為 `nil`
    let notice: OrderMergeNotice?
}

// MARK: - Init

extension OrderMergeViewState {

    /// 由共用模組的合併狀態建立
    ///
    /// - Parameters:
    ///   - state: 共用模組的合併狀態
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(_ state: SharedPresentation.ordermerge.OrderMergeState, reader: SharedFieldReader) {
        self.init(
            content: Content(state.content, reader: reader),
            searchText: state.searchText,
            step: Step(state.step),
            notice: state.notice.map { OrderMergeNotice($0) }
        )
    }
}

// MARK: - Nested Types

extension OrderMergeViewState {

    /// 讀取候選訂單的結果
    enum Content: Equatable, Sendable {

        /// 第一次讀取或重試中，還沒有內容
        case loading

        /// 還沒有任何內容可以顯示就失敗了
        case failed

        /// 已讀到訂單
        ///
        /// - Parameter sections: 依日期由新到舊的區段；沒有可合併或符合搜尋的訂單時是空陣列
        case loaded([OrderMergeSection])
    }

    /// 合併流程的步驟
    enum Step: Equatable, Sendable {

        /// 選擇要併入的訂單
        case selectCandidate

        /// 兩筆訂單的照片超過上限，挑選要保留的照片
        ///
        /// - Parameter selection: 可以保留的照片與上限
        case selectPhotos(OrderMergePhotoSelection)
    }
}

extension OrderMergeViewState.Content {

    /// 由共用模組的候選清單內容建立
    ///
    /// - Parameters:
    ///   - content: 共用模組的候選清單內容
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(
        _ content: any SharedPresentation.ordermerge.OrderMergeContent,
        reader: SharedFieldReader
    ) {
        switch content.sealedType() {
        case .loading:
            self = .loading

        case .failed:
            self = .failed

        case .loaded(let loaded):
            self = .loaded(loaded.value.sections.map { OrderMergeSection($0, reader: reader) })
        }
    }
}

extension OrderMergeViewState.Step {

    /// 由共用模組的步驟建立
    ///
    /// - Parameter step: 共用模組的步驟
    init(_ step: any SharedPresentation.ordermerge.OrderMergeStep) {
        switch step.sealedType() {
        case .selectCandidate:
            self = .selectCandidate

        case .selectPhotos(let selectPhotos):
            self = .selectPhotos(OrderMergePhotoSelection(selectPhotos.value))
        }
    }
}

// MARK: - Computed Properties

extension OrderMergeViewState {

    /// 挑選保留照片的內容；還在選擇訂單時為 `nil`
    var photoSelection: OrderMergePhotoSelection? {
        guard case .selectPhotos(let selection) = step else {
            return nil
        }
        return selection
    }

    /// 合併流程自己的 alert 是否正在呈現
    var isPresentingModal: Bool {
        notice != nil
    }

    #if DEBUG

    /// Preview 使用的固定候選清單，今天與昨天各一筆
    static var sample: OrderMergeViewState {
        makeSample(
            content: .loaded([
                OrderMergeSection(
                    id: Date(timeIntervalSince1970: 1_777_507_200),
                    title: .today,
                    candidates: [
                        OrderMergeCandidate(
                            id: "BL-2604-018",
                            customerName: "林書宇",
                            itemSummary: "Tamburins 香水 Chamo 50ml x1",
                            categories: ["美妝"],
                            chargedAmount: 11_800,
                            date: Date(timeIntervalSince1970: 1_777_507_200)
                        ),
                    ],
                    filterNotice: nil
                ),
                OrderMergeSection(
                    id: Date(timeIntervalSince1970: 1_777_420_800),
                    title: .yesterday,
                    candidates: [
                        OrderMergeCandidate(
                            id: "BL-2604-017",
                            customerName: "林書宇",
                            itemSummary: nil,
                            categories: [],
                            chargedAmount: 4_980,
                            date: Date(timeIntervalSince1970: 1_777_420_800)
                        ),
                    ],
                    filterNotice: OrderMergeSection.FilterNotice(
                        currencyCode: "KRW",
                        customerName: "林書宇"
                    )
                ),
            ])
        )
    }

    #endif
}

// MARK: - Internal Method

#if DEBUG

extension OrderMergeViewState {

    /// 建立 Preview、畫面快照與測試使用的固定內容
    ///
    /// - Parameters:
    ///   - content: 讀取候選訂單的結果與內容
    ///   - searchText: 搜尋框的文字
    ///   - step: 目前的步驟
    ///   - notice: 要告知使用者的事
    /// - Returns: 固定內容
    static func makeSample(
        content: Content = .loading,
        searchText: String = "",
        step: Step = .selectCandidate,
        notice: OrderMergeNotice? = nil
    ) -> OrderMergeViewState {
        OrderMergeViewState(
            content: content,
            searchText: searchText,
            step: step,
            notice: notice
        )
    }
}

#endif
