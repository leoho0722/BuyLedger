//
//  FeeItemManagementViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 費用項目管理畫面顯示的值，由共用模組的費用項目管理狀態對映
struct FeeItemManagementViewState: SharedViewState, Sendable {

    // MARK: - Properties

    /// 開啟中的新增或編輯表單；宣告在第一個，每次按鍵都不同，比較相等時不必比到清單
    let form: FeeItemEditForm?

    /// 費用項目，依名稱排序
    let items: [FeeItemListRow]

    /// 是否已經讀到費用項目；還沒讀到時清單沒有項目，但不代表主檔是空的
    let hasLoaded: Bool

    /// 最近一次讀取費用項目是否失敗
    let hasLoadFailed: Bool

    /// 正在確認刪除的費用項目名稱；沒有時為 `nil`
    let deletionCandidate: String?

    /// 要告知使用者的失敗；沒有時為 `nil`，表單開著時也可能有值
    let notice: LookupNotice?
}

// MARK: - Init

extension FeeItemManagementViewState {

    /// 由共用模組的費用項目管理狀態建立
    ///
    /// - Parameters:
    ///   - state: 共用模組的費用項目管理狀態
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(
        _ state: SharedPresentation.lookups.feeitems.FeeItemManagementState,
        reader: SharedFieldReader
    ) {
        let content = Content(state.content, reader: reader)
        self.init(
            form: state.form.map { FeeItemEditForm($0, reader: reader) },
            items: content.items,
            hasLoaded: content.hasLoaded,
            hasLoadFailed: content.hasLoadFailed,
            deletionCandidate: state.deletionCandidate,
            notice: state.notice.map { LookupNotice($0) }
        )
    }
}

// MARK: - Nested Types

extension FeeItemManagementViewState {

    /// 表單中可以取得鍵盤焦點的輸入欄
    enum FocusedField: Hashable, Sendable {

        /// 名稱欄
        case name

        /// 預設值欄
        case value
    }
}

private extension FeeItemManagementViewState {

    /// 清單區塊顯示的值
    struct Content {

        /// 費用項目，依名稱排序
        let items: [FeeItemListRow]

        /// 是否已經讀到費用項目
        let hasLoaded: Bool

        /// 最近一次讀取費用項目是否失敗
        let hasLoadFailed: Bool

        /// 由共用模組的清單內容建立；還沒讀到時沒有項目
        ///
        /// - Parameters:
        ///   - content: 共用模組的清單內容
        ///   - reader: 讀取以字串交出的數值
        @MainActor
        init(
            _ content: any SharedPresentation.lookups.feeitems.FeeItemManagementContent,
            reader: SharedFieldReader
        ) {
            switch content.sealedType() {
            case .loading:
                items = []
                hasLoaded = false
                hasLoadFailed = false

            case .failed:
                items = []
                hasLoaded = false
                hasLoadFailed = true

            case .loaded(let loaded):
                items = loaded.value.items.map { FeeItemListRow($0, reader: reader) }
                hasLoaded = true
                hasLoadFailed = loaded.value.isRefreshFailed
            }
        }
    }
}

// MARK: - Computed Properties

extension FeeItemManagementViewState {

    /// 費用項目名稱，畫面的清單以名稱定位列
    var itemNames: [String] {
        items.map(\.name)
    }

    /// 表單、刪除確認或通知其中一個正在呈現
    var isPresentingModal: Bool {
        form != nil || deletionCandidate != nil || notice != nil
    }

    #if DEBUG

    /// Preview 使用的固定內容，一筆比例費用與一筆固定金額費用
    static var sample: FeeItemManagementViewState {
        makeSample(items: [
            FeeItemListRow(name: "包材費", calculation: .fixedAmount, defaultValue: 30),
            FeeItemListRow(
                name: "平台手續費",
                calculation: .rate,
                defaultValue: Decimal(sign: .plus, exponent: -2, significand: 5)
            ),
        ])
    }

    #endif
}

// MARK: - Internal Method

extension FeeItemManagementViewState {

    /// 依名稱找出清單的一列
    ///
    /// - Parameter name: 費用項目名稱
    /// - Returns: 對應的列；清單沒有這個名稱時為 `nil`
    func item(named name: String) -> FeeItemListRow? {
        items.first { $0.name == name }
    }

    /// 表單關閉或數值欄消失時收起鍵盤，其他改變不影響焦點
    ///
    /// - Parameters:
    ///   - previous: 改變之前的畫面值
    ///   - current: 目前聚焦的輸入欄
    /// - Returns: 應該聚焦的輸入欄，`nil` 時收起鍵盤
    func resolvedFocus(from previous: Self, current: FocusedField?) -> FocusedField? {
        switch current {
        case .name:
            return form == nil ? nil : current

        case .value:
            return form?.value == nil ? nil : current

        case nil:
            return nil
        }
    }

    #if DEBUG

    /// 建立 Preview、畫面快照與測試使用的固定內容，沒有指定的欄位和讀到空的主檔時相同
    ///
    /// - Parameters:
    ///   - form: 開啟中的表單
    ///   - items: 費用項目
    ///   - hasLoaded: 是否已經讀到費用項目
    ///   - hasLoadFailed: 最近一次讀取是否失敗
    ///   - deletionCandidate: 正在確認刪除的費用項目名稱
    ///   - notice: 要告知使用者的失敗
    /// - Returns: 固定內容
    static func makeSample(
        form: FeeItemEditForm? = nil,
        items: [FeeItemListRow] = [],
        hasLoaded: Bool = true,
        hasLoadFailed: Bool = false,
        deletionCandidate: String? = nil,
        notice: LookupNotice? = nil
    ) -> FeeItemManagementViewState {
        FeeItemManagementViewState(
            form: form,
            items: items,
            hasLoaded: hasLoaded,
            hasLoadFailed: hasLoadFailed,
            deletionCandidate: deletionCandidate,
            notice: notice
        )
    }

    #endif
}
