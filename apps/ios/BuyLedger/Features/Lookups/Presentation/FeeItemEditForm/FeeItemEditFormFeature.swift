//
//  FeeItemEditFormFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import ComposableArchitecture
import Foundation

/// 費用項目表單送出前預檢名稱、值與計算方式，撞名可合併時呈現自己的確認框，通過後交給費用項目管理寫入
@Reducer
struct FeeItemEditFormFeature {

    // MARK: - State

    /// 費用項目表單的草稿、焦點、送出被擋下的原因與確認框狀態
    @ObservableState
    struct State: Equatable {

        /// 編輯前的費用項目，新增時為 `nil`
        let original: FeeItemInfo?

        /// 開啟表單時的主檔目錄，預檢與撞名判斷都以它為準
        let catalog: LookupCatalog

        /// 名稱輸入草稿
        var draftName: String

        /// 算法草稿，決定基準欄位是否顯示
        var draftCalculation: FeeCalculation

        /// 比例基準草稿，只在算法為比例時顯示
        var draftRateBase: FeeRateBase

        /// 尾數處理草稿
        var draftRounding: FeeRounding

        /// 預設值草稿，比例為百分比 (5 代表 5%)，固定金額為 TWD
        var draftValue: Decimal

        /// 新訂單自動帶入草稿
        var draftAppliesToNewOrders: Bool

        /// 送出被擋下的原因，顯示在表單上；`nil` 代表沒有
        var rejection: FeeItemRejection?

        /// 目前持有鍵盤焦點的欄位，`nil` 代表沒有
        var focusedField: Field?

        /// 目前呈現中的捨棄確認或合併確認
        @Presents var destination: Destination.State?

        /// 去除前後空白後的草稿名稱
        var trimmedName: String {
            draftName.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        /// 是否顯示比例基準欄位，算法為比例時才顯示
        var shouldShowRateBase: Bool {
            draftCalculation == .rate
        }

        /// 草稿組成的費用項目，名稱去除前後空白，比例的百分比捨入到兩位小數後轉成小數
        var candidate: FeeItemInfo {
            FeeItemInfo(
                name: trimmedName,
                calculation: draftCalculation,
                rateBase: draftRateBase,
                rounding: draftRounding,
                defaultValue: savedDefaultValue,
                appliesToNewOrders: draftAppliesToNewOrders
            )
        }

        /// 是否有未儲存的變更；草稿與開啟時不同即為已變更，新增時與預設草稿比較
        var isDirty: Bool {
            guard let original else {
                return !draftName.isEmpty
                    || draftCalculation != .fixedAmount
                    || draftRateBase != .chargedAmount
                    || draftRounding != .unrounded
                    || draftValue != 0
                    || draftAppliesToNewOrders
            }
            return candidate != original
        }

        /// 導覽列標題，新增或編輯費用項目
        var title: LocalizedStringResource {
            original == nil
                ? LookupCatalogKind.feeItem.addFormTitle
                : "orders.lookup.label.editFeeItem"
        }

        /// 提交按鈕的無障礙標籤，新增或儲存
        var submitTitle: LocalizedStringResource {
            original == nil ? "orders.list.button.add" : "orders.edit.button.save"
        }

        /// 建立費用項目表單，草稿從編輯的費用項目或預設值開始
        ///
        /// - Parameters:
        ///   - original: 編輯前的費用項目，新增時為 `nil`
        ///   - catalog: 開啟表單時的主檔目錄
        init(original: FeeItemInfo?, catalog: LookupCatalog) {
            self.original = original
            self.catalog = catalog
            draftName = original?.name ?? ""
            draftCalculation = original?.calculation ?? .fixedAmount
            draftRateBase = original?.rateBase ?? .chargedAmount
            draftRounding = original?.rounding ?? .unrounded
            draftValue = original.map {
                $0.calculation == .rate ? $0.defaultValue * 100 : $0.defaultValue
            } ?? 0
            draftAppliesToNewOrders = original?.appliesToNewOrders ?? false
        }

        /// 草稿預設值要保存的數值：固定金額原樣，比例由百分比換成小數
        ///
        /// - Note: 沒有改動的比例沿用原值，既有資料超過兩位小數時不因開啟或儲存表單而改變
        private var savedDefaultValue: Decimal {
            guard draftCalculation == .rate else {
                return draftValue
            }
            if let original,
               original.calculation == .rate,
               original.defaultValue * 100 == draftValue {
                return original.defaultValue
            }
            return draftValue.rateFromPercentage()
        }
    }

    // MARK: - Action

    /// 費用項目表單可處理的事件
    enum Action: BindableAction {

        /// 表單欄位的綁定寫入
        ///
        /// - Parameter action: 被綁定的欄位與新值
        case binding(BindingAction<State>)

        /// 使用者在表單上的操作
        ///
        /// - Parameter view: 使用者送出的表單操作
        case view(View)

        /// 交給費用項目管理的送出結果
        ///
        /// - Parameter delegate: 通過預檢的費用項目
        case delegate(Delegate)

        /// 表單的確認框呈現與按鈕事件
        ///
        /// - Parameter action: Destination 的呈現或操作事件
        case destination(PresentationAction<Destination.Action>)

        /// 使用者在表單上的操作
        @CasePathable
        enum View {

            /// 使用者按下取消鍵，有未儲存變更時呈現捨棄確認，否則關閉表單
            case cancelButtonTapped

            /// 使用者按下儲存，通過預檢後交由費用項目管理寫入
            case saveButtonTapped
        }

        /// 交給費用項目管理的送出結果
        @CasePathable
        enum Delegate: Equatable {

            /// 表單通過預檢，交由費用項目管理寫入
            ///
            /// - Parameter submission: 送出的費用項目與撞名處理方式
            case saved(FeeItemEditSubmission)
        }
    }

    // MARK: - Dependencies

    /// 關閉目前的表單，取消與捨棄由 reducer 執行，不依賴 `View` 的 `dismiss`
    @Dependency(\.dismiss) private var dismiss

    // MARK: - Body

    /// 組合欄位綁定、送出與確認框的 reducer，送出的預檢由 `core(state:action:)` 處理
    var body: some ReducerOf<Self> {
        BindingReducer()

        Reduce(core)
            .ifLet(\.$destination, action: \.destination)
    }
}

// MARK: - Nested Types

extension FeeItemEditFormFeature {

    /// 費用項目編輯表單可呈現的確認或提示
    @Reducer
    enum Destination {

        /// 顯示確認或提示的 alert
        ///
        /// - Parameter alert: 要呈現的標題、訊息與按鈕
        @ReducerCaseIgnored case alert(AlertState<Alert>)

        /// Destination 可接收的 alert 事件
        @CasePathable
        enum Action {

            /// alert 的按鈕事件
            ///
            /// - Parameter action: 使用者選取的選項
            case alert(Alert)
        }

        /// 捨棄確認與合併確認的選項
        @CasePathable
        enum Alert: Equatable {

            /// 捨棄未儲存的變更並關閉表單
            case discardChanges

            /// 合併進既有費用項目，保留既有設定
            case mergeKeepingExisting

            /// 合併進既有費用項目，改用表單上的設定
            case mergeUsingEdited
        }
    }

    /// 表單中可持有鍵盤焦點的欄位
    enum Field: Hashable, Sendable {

        /// 名稱欄位
        case name

        /// 預設值欄位
        case value
    }
}

// MARK: - Internal Method

extension FeeItemEditFormFeature.Destination.State {

    /// 建立未儲存變更的捨棄確認，文案與既有主檔表單相同
    ///
    /// - Returns: 捨棄或繼續編輯的確認框
    static func discardConfirmation() -> Self {
        .alert(
            AlertState {
                TextState("orders.list.label.discardChanges")
            } actions: {
                ButtonState(role: .destructive, action: .discardChanges) {
                    TextState("orders.list.label.discardChanges")
                }
                ButtonState(role: .cancel) {
                    TextState("orders.list.label.keepEditing")
                }
            } message: {
                TextState("orders.lookup.message.itemHasUnsaved")
            }
        )
    }

    /// 建立撞名且可合併時的確認框，說明名稱已存在，三個動作分別是保留既有設定、改用新設定與取消
    ///
    /// - Returns: 合併確認框
    static func mergeConfirmation() -> Self {
        .alert(
            AlertState {
                TextState("orders.lookup.label.feeItemMergeTitle")
            } actions: {
                ButtonState(action: .mergeKeepingExisting) {
                    TextState("orders.lookup.label.mergeKeepExisting")
                }
                ButtonState(action: .mergeUsingEdited) {
                    TextState("orders.lookup.label.mergeUseEdited")
                }
                ButtonState(role: .cancel) {
                    TextState("common.action.cancel")
                }
            } message: {
                TextState("orders.lookup.message.feeItemMergeNotice")
            }
        )
    }
}

// MARK: - Equatable

extension FeeItemEditFormFeature.Destination.State: Equatable {}

// MARK: - Private Method

private extension FeeItemEditFormFeature {

    /// 處理表單事件，更新狀態並回傳要執行的效果
    ///
    /// - Parameters:
    ///   - state: 目前的表單狀態
    ///   - action: 這次收到的表單事件
    /// - Returns: 要交給費用項目管理的送出結果或關閉表單的效果，沒有就回 `.none`
    func core(state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case .binding:
            state.rejection = nil
            return .none

        case .view(.cancelButtonTapped):
            guard state.isDirty else {
                return .run { _ in await dismiss() }
            }
            state.destination = .discardConfirmation()
            return .none

        case .view(.saveButtonTapped):
            return submit(state: &state)

        case .delegate:
            return .none

        case .destination(.presented(.alert(.discardChanges))):
            return .run { _ in await dismiss() }

        case .destination(.presented(.alert(.mergeKeepingExisting))):
            return mergeSubmit(state: state, collision: .mergeKeepingExisting)

        case .destination(.presented(.alert(.mergeUsingEdited))):
            return mergeSubmit(state: state, collision: .mergeUsingEdited)

        case .destination:
            return .none
        }
    }

    /// 送出前預檢：依序檢查值、名稱與撞名、被訂單來源引用的算法，撞名可合併時呈現合併確認，通過後交給費用項目管理寫入
    ///
    /// - Parameter state: 目前的表單狀態，被擋下時寫入原因
    /// - Returns: 通過時送出結果，被擋下或要呈現合併確認時沒有效果
    func submit(state: inout State) -> Effect<Action> {
        state.rejection = nil
        let candidate = state.candidate
        if let violation = FeeItemRules.violation(of: candidate) {
            state.rejection = .invalidValue(violation)
            return .none
        }
        if let original = state.original {
            let collision = candidate.name == original.name
                ? nil
                : state.catalog.feeItems.first { $0.name == candidate.name }
            if let collision {
                let orderSources = state.catalog.orderSourceInfos
                let blockers = FeeItemRules.mergeBlockers(
                    renamed: original,
                    edited: candidate,
                    existing: collision,
                    in: orderSources
                )
                if !blockers.isEmpty {
                    state.rejection = .calculationLocked(referencingOrderSources: blockers)
                    return .none
                }
                state.destination = .mergeConfirmation()
                return .none
            } else {
                return submitEdit(original: original, candidate: candidate, state: &state)
            }
        }
        if state.catalog.feeItems.contains(where: { $0.name == candidate.name }) {
            state.rejection = .nameAlreadyUsed
            return .none
        }
        let submission = FeeItemEditSubmission(
            originalName: nil,
            item: candidate,
            collision: .refuse
        )
        return .send(.delegate(.saved(submission)))
    }

    /// 不撞名的編輯送出前檢查被訂單來源引用的算法，未被鎖定時送出修改
    ///
    /// - Parameters:
    ///   - original: 編輯前的費用項目
    ///   - candidate: 草稿組成的費用項目
    ///   - state: 目前的表單狀態，算法被鎖定時寫入原因
    /// - Returns: 通過時送出結果，算法被鎖定時沒有效果
    func submitEdit(
        original: FeeItemInfo,
        candidate: FeeItemInfo,
        state: inout State
    ) -> Effect<Action> {
        let orderSources = state.catalog.orderSourceInfos
        let locked = FeeItemRules.orderSourcesBlockingCalculationChange(
            from: original,
            to: candidate,
            in: orderSources
        )
        if !locked.isEmpty {
            state.rejection = .calculationLocked(referencingOrderSources: locked)
            return .none
        }
        let submission = FeeItemEditSubmission(
            originalName: original.name,
            item: candidate,
            collision: .refuse
        )
        return .send(.delegate(.saved(submission)))
    }

    /// 合併確認選定後，以選定的撞名處理方式送出表單的費用項目
    ///
    /// - Parameters:
    ///   - state: 目前的表單狀態
    ///   - collision: 選定的撞名處理方式
    /// - Returns: 送出結果的效果
    func mergeSubmit(state: State, collision: FeeItemCollisionPolicy) -> Effect<Action> {
        let submission = FeeItemEditSubmission(
            originalName: state.original?.name,
            item: state.candidate,
            collision: collision
        )
        return .send(.delegate(.saved(submission)))
    }
}
