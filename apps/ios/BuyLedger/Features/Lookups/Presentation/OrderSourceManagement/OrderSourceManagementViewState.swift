//
//  OrderSourceManagementViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 訂單來源管理畫面顯示的值，由共用模組的訂單來源管理狀態對映
struct OrderSourceManagementViewState: SharedViewState, Sendable {

    // MARK: - Properties

    /// 開啟中的新增或編輯表單；宣告在第一個，每次按鍵都不同，比較相等時不必比到清單
    let form: Form?

    /// 訂單來源名稱
    let names: [String]

    /// 是否已經讀到訂單來源；還沒讀到時清單沒有項目，但不代表主檔是空的
    let hasLoaded: Bool

    /// 最近一次讀取訂單來源是否失敗
    let hasLoadFailed: Bool

    /// 正在確認刪除的訂單來源名稱；沒有時為 `nil`
    let deletionCandidate: String?

    /// 要告知使用者的失敗；沒有時為 `nil`，表單開著時也可能有值
    let notice: LookupNotice?
}

// MARK: - Init

extension OrderSourceManagementViewState {

    /// 由共用模組的訂單來源管理狀態建立
    ///
    /// - Parameters:
    ///   - state: 共用模組的訂單來源管理狀態
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(
        _ state: SharedPresentation.lookups.ordersources.OrderSourceManagementState,
        reader: SharedFieldReader
    ) {
        let content = Content(state.content)
        self.init(
            form: state.form.map { Form($0, reader: reader) },
            names: content.names,
            hasLoaded: content.hasLoaded,
            hasLoadFailed: content.hasLoadFailed,
            deletionCandidate: state.deletionCandidate,
            notice: state.notice.map { LookupNotice($0) }
        )
    }
}

// MARK: - Nested Types

extension OrderSourceManagementViewState {

    /// 開啟中的表單
    enum Form: Equatable, Sendable {

        /// 新增訂單來源，只輸入名稱
        ///
        /// - Parameter form: 新增表單的值
        case addition(LookupAddForm)

        /// 編輯訂單來源的名稱、費用與接受的付款方式
        ///
        /// - Parameter form: 編輯表單的值
        case editing(OrderSourceEditForm)
    }

    /// 表單中可以取得鍵盤焦點的輸入欄
    enum FocusedField: Hashable, Sendable {

        /// 名稱欄
        case name

        /// 訂單來源自身費用的數值欄
        ///
        /// - Parameter feeItemName: 費用項目名稱
        case orderSourceFee(feeItemName: String)

        /// 接受的付款方式底下費用的數值欄
        ///
        /// - Parameters:
        ///   - paymentMethodName: 付款方式名稱
        ///   - feeItemName: 費用項目名稱
        case paymentFee(paymentMethodName: String, feeItemName: String)
    }
}

private extension OrderSourceManagementViewState {

    /// 清單區塊顯示的值
    struct Content {

        /// 訂單來源名稱
        let names: [String]

        /// 是否已經讀到訂單來源
        let hasLoaded: Bool

        /// 最近一次讀取訂單來源是否失敗
        let hasLoadFailed: Bool

        /// 由共用模組的清單內容建立；還沒讀到時沒有項目
        ///
        /// - Parameter content: 共用模組的清單內容
        init(_ content: any SharedPresentation.lookups.ordersources.OrderSourceManagementContent) {
            switch content.sealedType() {
            case .loading:
                names = []
                hasLoaded = false
                hasLoadFailed = false

            case .failed:
                names = []
                hasLoaded = false
                hasLoadFailed = true

            case .loaded(let loaded):
                names = loaded.value.items
                hasLoaded = true
                hasLoadFailed = loaded.value.isRefreshFailed
            }
        }
    }
}

extension OrderSourceManagementViewState.Form {

    /// 由共用模組的表單建立
    ///
    /// - Parameters:
    ///   - form: 共用模組的表單
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(
        _ form: any SharedPresentation.lookups.ordersources.OrderSourceManagementForm,
        reader: SharedFieldReader
    ) {
        switch form.sealedType() {
        case .add(let addition):
            self = .addition(LookupAddForm(addition.value.form))

        case .edit(let editing):
            self = .editing(OrderSourceEditForm(editing.value.form, reader: reader))
        }
    }

    /// 新增表單的值；開啟的是編輯表單時為 `nil`
    var addition: LookupAddForm? {
        guard case .addition(let form) = self else {
            return nil
        }
        return form
    }

    /// 編輯表單的值；開啟的是新增表單時為 `nil`
    var editing: OrderSourceEditForm? {
        guard case .editing(let form) = self else {
            return nil
        }
        return form
    }
}

// MARK: - Identifiable

extension OrderSourceManagementViewState.Form: Identifiable {

    /// 以編輯前的名稱為識別值，新增時為 `nil`；載入最新內容後仍是同一張表單
    var id: String? {
        editing?.originalName
    }
}

// MARK: - Computed Properties

extension OrderSourceManagementViewState {

    /// 表單、刪除確認或通知其中一個正在呈現
    var isPresentingModal: Bool {
        form != nil || deletionCandidate != nil || notice != nil
    }

    #if DEBUG

    /// Preview 使用的固定內容，三個訂單來源
    static var sample: OrderSourceManagementViewState {
        makeSample(names: ["蝦皮", "Instagram", "朋友推薦"])
    }

    #endif
}

// MARK: - Internal Method

extension OrderSourceManagementViewState {

    /// 表單關閉、數值欄所在的列消失或數值讀不懂時收起鍵盤，其他改變不影響焦點
    ///
    /// - Parameters:
    ///   - previous: 改變之前的畫面值
    ///   - current: 目前聚焦的輸入欄
    /// - Returns: 應該聚焦的輸入欄，`nil` 時收起鍵盤
    func resolvedFocus(from previous: Self, current: FocusedField?) -> FocusedField? {
        switch current {
        case .name:
            return form == nil ? nil : current

        case .orderSourceFee(let feeItemName):
            return form?.editing?.feeValue(of: feeItemName) == nil ? nil : current

        case .paymentFee(let paymentMethodName, let feeItemName):
            let value = form?.editing?.paymentFeeValue(of: feeItemName, under: paymentMethodName)
            return value == nil ? nil : current

        case nil:
            return nil
        }
    }

    #if DEBUG

    /// 建立 Preview、畫面快照與測試使用的固定內容，沒有指定的欄位和讀到空的主檔時相同
    ///
    /// - Parameters:
    ///   - form: 開啟中的表單
    ///   - names: 訂單來源名稱
    ///   - hasLoaded: 是否已經讀到訂單來源
    ///   - hasLoadFailed: 最近一次讀取是否失敗
    ///   - deletionCandidate: 正在確認刪除的訂單來源名稱
    ///   - notice: 要告知使用者的失敗
    /// - Returns: 固定內容
    static func makeSample(
        form: Form? = nil,
        names: [String] = [],
        hasLoaded: Bool = true,
        hasLoadFailed: Bool = false,
        deletionCandidate: String? = nil,
        notice: LookupNotice? = nil
    ) -> OrderSourceManagementViewState {
        OrderSourceManagementViewState(
            form: form,
            names: names,
            hasLoaded: hasLoaded,
            hasLoadFailed: hasLoadFailed,
            deletionCandidate: deletionCandidate,
            notice: notice
        )
    }

    #endif
}
