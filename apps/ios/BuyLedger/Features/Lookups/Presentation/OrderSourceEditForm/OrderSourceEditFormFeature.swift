//
//  OrderSourceEditFormFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import ComposableArchitecture
import Foundation

/// 編輯訂單來源的表單：名稱、訂單來源自身的費用、接受的付款方式與各自的費用，撞名時呈現自己的合併確認，通過後交給訂單來源管理寫入
@Reducer
struct OrderSourceEditFormFeature {

    // MARK: - State

    /// 訂單來源表單的草稿、焦點、送出被擋下的原因與確認框狀態
    @ObservableState
    struct State: Equatable {

        /// 編輯前的訂單來源與整份設定
        let original: OrderSourceInfo

        /// 開啟表單時的主檔目錄，可選項目與數值的算法都以它為準
        let catalog: LookupCatalog

        /// 名稱輸入草稿
        var draftName: String

        /// 訂單來源自身的費用草稿，依加入的順序，同一清單內不重複
        var draftFees: [OrderSourceFeeDraft]

        /// 接受的付款方式草稿，依加入的順序，同一清單內不重複
        var draftAcceptedPaymentMethods: [AcceptedPaymentMethodDraft]

        /// 送出被擋下的原因，顯示在表單上；`nil` 代表沒有
        var problem: OrderSourceEditProblem?

        /// 目前持有鍵盤焦點的欄位
        var focusedField: Field?

        /// 目前呈現中的捨棄確認或合併確認
        @Presents var destination: Destination.State?

        /// 去除前後空白後的草稿名稱
        var trimmedName: String {
            draftName.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        /// 草稿組成的訂單來源，名稱去除前後空白，比例的百分比捨入到兩位小數後轉成小數
        var candidate: OrderSourceInfo {
            OrderSourceInfo(
                name: trimmedName,
                fees: draftFees.map { feeValue($0, savedIn: original.fees) },
                acceptedPaymentMethods: draftAcceptedPaymentMethods.map {
                    acceptedPaymentMethod($0)
                }
            )
        }

        /// 是否有未儲存的變更，草稿與開啟時不同即為已變更
        var isDirty: Bool {
            candidate != original
        }

        /// 是否還能新增自身費用，目錄內沒有可選的費用項目時不能新增
        var canAddOrderSourceFee: Bool {
            !orderSourceFeeOptions(current: nil).isEmpty
        }

        /// 是否還能新增接受的付款方式，目錄內沒有可選的付款方式時不能新增
        var canAddAcceptedPaymentMethod: Bool {
            !paymentMethodOptions(current: nil).isEmpty
        }

        /// 自身費用清單的列，序位依清單順序配發，畫面以它掛上無障礙識別碼
        var orderSourceFeeRows: [OrderSourceFeeRow] {
            draftFees.enumerated().map { index, draft in
                OrderSourceFeeRow(index: index, draft: draft)
            }
        }

        /// 接受的付款方式區段，序位依清單順序配發；底下的費用列序位在所有付款方式之間攤平連續編號
        var acceptedPaymentMethodRows: [AcceptedPaymentMethodRow] {
            var rows: [AcceptedPaymentMethodRow] = []
            var feeIndex = 0
            for (index, method) in draftAcceptedPaymentMethods.enumerated() {
                var fees: [PaymentFeeRow] = []
                for fee in method.fees {
                    fees.append(
                        PaymentFeeRow(
                            index: feeIndex,
                            paymentMethodName: method.paymentMethodName,
                            draft: fee
                        )
                    )
                    feeIndex += 1
                }
                rows.append(AcceptedPaymentMethodRow(index: index, draft: method, fees: fees))
            }
            return rows
        }

        /// 建立訂單來源表單，草稿從編輯的訂單來源開始，比例以百分比顯示
        ///
        /// - Parameters:
        ///   - original: 編輯前的訂單來源與整份設定
        ///   - catalog: 開啟表單時的主檔目錄
        init(original: OrderSourceInfo, catalog: LookupCatalog) {
            self.original = original
            self.catalog = catalog
            draftName = original.name
            draftFees = original.fees.map { OrderSourceFeeDraft($0, in: catalog) }
            draftAcceptedPaymentMethods = original.acceptedPaymentMethods.map {
                AcceptedPaymentMethodDraft(
                    paymentMethodName: $0.paymentMethodName,
                    fees: $0.fees.map {
                        OrderSourceFeeDraft($0, in: catalog)
                    },
                    savedFees: $0.fees
                )
            }
        }

        /// 列出訂單來源自身費用可選的費用項目：目錄內既有的，排除自身費用已有的與任一接受的付款方式已有的 (`current` 除外)，依名稱排序
        ///
        /// - Parameter current: 正在編輯的那一列的費用項目名稱，它本身仍可選
        /// - Returns: 可選的費用項目
        func orderSourceFeeOptions(current: String?) -> [FeeItemInfo] {
            var excluded = Set(draftFees.map(\.feeItemName))
            if let current {
                excluded.remove(current)
            }
            let combinationNames = draftAcceptedPaymentMethods.flatMap {
                $0.fees.map(\.feeItemName)
            }
            excluded.formUnion(combinationNames)
            return sortedFeeItems(excluding: excluded)
        }

        /// 列出接受的付款方式底下費用可選的費用項目：目錄內既有的，排除自身費用已有的與同一付款方式已有的 (`current` 除外)，依名稱排序
        ///
        /// - Parameters:
        ///   - paymentMethodName: 付款方式名稱
        ///   - current: 正在編輯的那一列的費用項目名稱，它本身仍可選
        /// - Returns: 可選的費用項目；其他付款方式已有的費用項目仍可選
        func paymentFeeOptions(paymentMethodName: String, current: String?) -> [FeeItemInfo] {
            var excluded = Set(draftFees.map(\.feeItemName))
            let methodFeeNames = draftAcceptedPaymentMethods
                .first { $0.paymentMethodName == paymentMethodName }
                .map { $0.fees.map(\.feeItemName) } ?? []
            var sameMethod = Set(methodFeeNames)
            if let current {
                sameMethod.remove(current)
            }
            excluded.formUnion(sameMethod)
            return sortedFeeItems(excluding: excluded)
        }

        /// 列出接受的付款方式可選項目：目錄內既有的，排除已接受的 (`current` 除外)，依名稱排序
        ///
        /// - Parameter current: 正在編輯的那一列的付款方式名稱，它本身仍可選
        /// - Returns: 可選的付款方式
        func paymentMethodOptions(current: String?) -> [PaymentMethodInfo] {
            var excluded = Set(draftAcceptedPaymentMethods.map(\.paymentMethodName))
            if let current {
                excluded.remove(current)
            }
            return catalog.paymentMethods
                .filter { !excluded.contains($0.name) }
                .sorted { lhs, rhs in
                    LookupNameOrdering.areInIncreasingOrder(lhs.name, rhs.name)
                }
        }

        /// 是否還能在某個付款方式底下新增費用，該付款方式底下沒有可選的費用項目時不能新增
        ///
        /// - Parameter paymentMethodName: 付款方式名稱
        /// - Returns: 還有可選的費用項目時為 `true`
        func canAddPaymentFee(paymentMethodName: String) -> Bool {
            !paymentFeeOptions(paymentMethodName: paymentMethodName, current: nil).isEmpty
        }

        /// 更新某個付款方式底下的費用草稿，付款方式不存在時不動
        ///
        /// - Parameters:
        ///   - paymentMethodName: 付款方式名稱
        ///   - update: 對該付款方式費用清單的修改
        mutating func updatePaymentFees(
            of paymentMethodName: String,
            _ update: (inout [OrderSourceFeeDraft]) -> Void
        ) {
            draftAcceptedPaymentMethods = draftAcceptedPaymentMethods.map { method in
                guard method.paymentMethodName == paymentMethodName else {
                    return method
                }
                var fees = method.fees
                update(&fees)
                return AcceptedPaymentMethodDraft(
                    paymentMethodName: method.paymentMethodName,
                    fees: fees,
                    savedFees: method.savedFees
                )
            }
        }

        /// 將接受的付款方式草稿換算為保存的設定，底下的費用逐筆換算
        ///
        /// - Parameter draft: 接受的付款方式草稿
        /// - Returns: 保存的付款方式與費用
        private func acceptedPaymentMethod(
            _ draft: AcceptedPaymentMethodDraft
        ) -> AcceptedPaymentMethod {
            AcceptedPaymentMethod(
                paymentMethodName: draft.paymentMethodName,
                fees: draft.fees.map { feeValue($0, savedIn: draft.savedFees) }
            )
        }

        /// 將草稿的數值換算為保存的數值，比例的百分比捨入到兩位小數後除以 100，固定金額原樣
        ///
        /// - Parameters:
        ///   - draft: 草稿的一列
        ///   - savedFees: 同一份清單開啟表單時保存的費用
        /// - Returns: 保存的費用；比例沒有改動時沿用 `savedFees` 的原值，既有資料超過兩位小數時不因儲存而改變
        private func feeValue(
            _ draft: OrderSourceFeeDraft,
            savedIn savedFees: [FeeItemValue]
        ) -> FeeItemValue {
            let calculation = catalog.feeItems.first { $0.name == draft.feeItemName }?.calculation
            guard calculation == .rate else {
                return FeeItemValue(feeItemName: draft.feeItemName, value: draft.value)
            }
            let savedFee = savedFees.first { $0.feeItemName == draft.feeItemName }
            if let savedFee, savedFee.value * 100 == draft.value {
                return savedFee
            }
            return FeeItemValue(
                feeItemName: draft.feeItemName,
                value: draft.value.rateFromPercentage()
            )
        }

        /// 取出依名稱排序的費用項目，排除指定的名稱
        ///
        /// - Parameter names: 要排除的費用項目名稱
        /// - Returns: 目錄內其餘的費用項目
        private func sortedFeeItems(excluding names: Set<String>) -> [FeeItemInfo] {
            catalog.feeItems
                .filter { !names.contains($0.name) }
                .sorted { lhs, rhs in
                    LookupNameOrdering.areInIncreasingOrder(lhs.name, rhs.name)
                }
        }
    }

    // MARK: - Action

    /// 訂單來源表單可處理的事件
    enum Action: BindableAction {

        /// 表單欄位的綁定寫入
        ///
        /// - Parameter action: 被綁定的欄位與新值
        case binding(BindingAction<State>)

        /// 使用者在表單上的操作
        ///
        /// - Parameter view: 使用者送出的表單操作
        case view(View)

        /// 交給訂單來源管理的送出結果
        ///
        /// - Parameter delegate: 通過預檢的訂單來源與撞名處理方式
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

            /// 使用者按下儲存，通過預檢後交由訂單來源管理寫入
            case saveButtonTapped

            /// 使用者新增一列自身費用，選項為第一個可選的費用項目
            case addOrderSourceFeeButtonTapped

            /// 使用者刪除自身費用的一列
            ///
            /// - Parameter feeItemName: 該列的費用項目名稱
            case removeOrderSourceFeeButtonTapped(feeItemName: String)

            /// 使用者改選自身費用那一列的費用項目
            ///
            /// - Parameters:
            ///   - previous: 原本的費用項目名稱
            ///   - selected: 改選的費用項目名稱
            case orderSourceFeeItemSelected(previous: String, selected: String)

            /// 使用者輸入自身費用的數值，比例為百分比
            ///
            /// - Parameters:
            ///   - feeItemName: 該列的費用項目名稱
            ///   - value: 輸入的數值
            case orderSourceFeeValueChanged(feeItemName: String, value: Decimal)

            /// 使用者新增一個接受的付款方式，選項為第一個可選的付款方式
            case addAcceptedPaymentMethodButtonTapped

            /// 使用者刪除一個接受的付款方式
            ///
            /// - Parameter paymentMethodName: 該付款方式名稱
            case removeAcceptedPaymentMethodButtonTapped(paymentMethodName: String)

            /// 使用者改選接受的付款方式
            ///
            /// - Parameters:
            ///   - previous: 原本的付款方式名稱
            ///   - selected: 改選的付款方式名稱
            case acceptedPaymentMethodSelected(previous: String, selected: String)

            /// 使用者在某個付款方式底下新增一列費用，選項為第一個可選的費用項目
            ///
            /// - Parameter paymentMethodName: 付款方式名稱
            case addPaymentFeeButtonTapped(paymentMethodName: String)

            /// 使用者刪除某個付款方式底下的一列費用
            ///
            /// - Parameters:
            ///   - paymentMethodName: 付款方式名稱
            ///   - feeItemName: 該列的費用項目名稱
            case removePaymentFeeButtonTapped(paymentMethodName: String, feeItemName: String)

            /// 使用者改選某個付款方式底下那一列的費用項目
            ///
            /// - Parameters:
            ///   - paymentMethodName: 付款方式名稱
            ///   - previous: 原本的費用項目名稱
            ///   - selected: 改選的費用項目名稱
            case paymentFeeItemSelected(paymentMethodName: String, previous: String, selected: String)

            /// 使用者輸入某個付款方式底下費用的數值，比例為百分比
            ///
            /// - Parameters:
            ///   - paymentMethodName: 付款方式名稱
            ///   - feeItemName: 該列的費用項目名稱
            ///   - value: 輸入的數值
            case paymentFeeValueChanged(paymentMethodName: String, feeItemName: String, value: Decimal)
        }

        /// 交給訂單來源管理的送出結果
        @CasePathable
        enum Delegate: Equatable {

            /// 表單通過預檢，交由訂單來源管理寫入
            ///
            /// - Parameter submission: 送出的訂單來源與撞名處理方式
            case saved(OrderSourceEditSubmission)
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

extension OrderSourceEditFormFeature {

    /// 訂單來源編輯表單可呈現的確認或提示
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

            /// 與既有的訂單來源合併，取聯集
            case merge
        }
    }

    /// 表單中可持有鍵盤焦點的欄位，每個輸入欄以一個值表示
    enum Field: Hashable, Sendable {

        /// 名稱欄位
        case name

        /// 訂單來源自身費用的數值欄位
        ///
        /// - Parameter feeItemName: 費用項目名稱
        case orderSourceFee(feeItemName: String)

        /// 接受的付款方式底下費用的數值欄位
        ///
        /// - Parameters:
        ///   - paymentMethodName: 付款方式名稱
        ///   - feeItemName: 費用項目名稱
        case paymentFee(paymentMethodName: String, feeItemName: String)
    }
}

// MARK: - Internal Method

extension OrderSourceEditFormFeature.Destination.State {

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

    /// 建立撞名且可合併時的確認框，說明名稱已存在與合併的聯集規則，兩個動作分別是合併與取消
    ///
    /// - Returns: 合併確認框
    static func mergeConfirmation() -> Self {
        .alert(
            AlertState {
                TextState("orders.lookup.label.orderSourceMergeTitle")
            } actions: {
                ButtonState(action: .merge) {
                    TextState("orders.lookup.label.mergeConfirm")
                }
                ButtonState(role: .cancel) {
                    TextState("common.action.cancel")
                }
            } message: {
                TextState("orders.lookup.message.orderSourceMergeNotice")
            }
        )
    }
}

// MARK: - Equatable

extension OrderSourceEditFormFeature.Destination.State: Equatable {}

// MARK: - Private Method

private extension OrderSourceEditFormFeature {

    /// 處理表單事件，更新草稿並回傳要執行的效果
    ///
    /// - Parameters:
    ///   - state: 目前的表單狀態
    ///   - action: 這次收到的表單事件
    /// - Returns: 要交給訂單來源管理的送出結果或關閉表單的效果，沒有就回 `.none`
    func core(state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case .binding:
            state.problem = nil
            return .none

        case .view(.cancelButtonTapped):
            guard state.isDirty else {
                return .run { _ in await dismiss() }
            }
            state.destination = .discardConfirmation()
            return .none

        case .view(.saveButtonTapped):
            return validateAndSubmit(state: &state)

        case .view(.addOrderSourceFeeButtonTapped):
            state.problem = nil
            guard let option = state.orderSourceFeeOptions(current: nil).first else {
                return .none
            }
            state.draftFees.append(OrderSourceFeeDraft(defaultFor: option))
            return .none

        case .view(.removeOrderSourceFeeButtonTapped(let feeItemName)):
            state.problem = nil
            state.draftFees.removeAll { $0.feeItemName == feeItemName }
            return .none

        case .view(.orderSourceFeeItemSelected(let previous, let selected)):
            state.problem = nil
            guard let item = state.catalog.feeItems.first(where: { $0.name == selected }) else {
                return .none
            }
            state.draftFees = state.draftFees.map {
                $0.feeItemName == previous ? OrderSourceFeeDraft(defaultFor: item) : $0
            }
            return .none

        case .view(.orderSourceFeeValueChanged(let feeItemName, let value)):
            state.problem = nil
            state.draftFees = state.draftFees.map {
                $0.feeItemName == feeItemName
                    ? OrderSourceFeeDraft(feeItemName: feeItemName, value: value)
                    : $0
            }
            return .none

        case .view(.addAcceptedPaymentMethodButtonTapped):
            state.problem = nil
            guard let option = state.paymentMethodOptions(current: nil).first else {
                return .none
            }
            state.draftAcceptedPaymentMethods.append(
                AcceptedPaymentMethodDraft(paymentMethodName: option.name, fees: [], savedFees: [])
            )
            return .none

        case .view(.removeAcceptedPaymentMethodButtonTapped(let paymentMethodName)):
            state.problem = nil
            state.draftAcceptedPaymentMethods.removeAll {
                $0.paymentMethodName == paymentMethodName
            }
            return .none

        case .view(.acceptedPaymentMethodSelected(let previous, let selected)):
            state.problem = nil
            state.draftAcceptedPaymentMethods = state.draftAcceptedPaymentMethods.map { method in
                guard method.paymentMethodName == previous else {
                    return method
                }
                return AcceptedPaymentMethodDraft(
                    paymentMethodName: selected,
                    fees: method.fees,
                    savedFees: method.savedFees
                )
            }
            return .none

        case .view(.addPaymentFeeButtonTapped(let paymentMethodName)):
            return addPaymentFee(paymentMethodName: paymentMethodName, state: &state)

        case .view(.removePaymentFeeButtonTapped(let paymentMethodName, let feeItemName)):
            state.problem = nil
            state.updatePaymentFees(of: paymentMethodName) {
                $0.removeAll {
                    $0.feeItemName == feeItemName
                }
            }
            return .none

        case .view(.paymentFeeItemSelected(let paymentMethodName, let previous, let selected)):
            state.problem = nil
            guard let item = state.catalog.feeItems.first(where: { $0.name == selected }) else {
                return .none
            }
            state.updatePaymentFees(of: paymentMethodName) {
                $0 = $0.map {
                    $0.feeItemName == previous ? OrderSourceFeeDraft(defaultFor: item) : $0
                }
            }
            return .none

        case .view(.paymentFeeValueChanged(let paymentMethodName, let feeItemName, let value)):
            state.problem = nil
            state.updatePaymentFees(of: paymentMethodName) {
                $0 = $0.map {
                    $0.feeItemName == feeItemName
                        ? OrderSourceFeeDraft(feeItemName: feeItemName, value: value)
                        : $0
                }
            }
            return .none

        case .delegate:
            return .none

        case .destination(.presented(.alert(.discardChanges))):
            return .run { _ in await dismiss() }

        case .destination(.presented(.alert(.merge))):
            return submit(state: state, collision: .merge)

        case .destination:
            return .none
        }
    }

    /// 送出前預檢：名稱空白與設定不合法時把原因留在表單，撞名時呈現合併確認，都通過才交給訂單來源管理寫入
    ///
    /// - Parameter state: 目前的表單狀態，預檢結果寫回這裡
    /// - Returns: 通過預檢時送出結果的效果，否則為 `.none`
    func validateAndSubmit(state: inout State) -> Effect<Action> {
        state.problem = nil
        if state.trimmedName.isEmpty {
            state.problem = .emptyName
            return .none
        }
        if let violation = OrderSourceConfigurationRules.violation(
            of: state.candidate,
            feeItems: state.catalog.feeItems,
            paymentMethods: state.catalog.paymentMethods
        ) {
            state.problem = .invalidConfiguration(violation)
            return .none
        }
        if state.trimmedName != state.original.name,
           state.catalog.orderSourceInfos.contains(where: { $0.name == state.trimmedName }) {
            state.destination = .mergeConfirmation()
            return .none
        }
        return submit(state: state, collision: .refuse)
    }

    /// 以指定的撞名處理方式送出草稿的訂單來源
    ///
    /// - Parameters:
    ///   - state: 目前的表單狀態
    ///   - collision: 撞名處理方式
    /// - Returns: 送出結果的效果
    func submit(state: State, collision: OrderSourceCollisionPolicy) -> Effect<Action> {
        let submission = OrderSourceEditSubmission(
            originalName: state.original.name,
            edited: state.candidate,
            collision: collision
        )
        return .send(.delegate(.saved(submission)))
    }

    /// 在接受的付款方式底下新增一筆費用，帶入第一個尚未使用的費用項目；沒有可選的費用項目時不新增
    ///
    /// - Parameters:
    ///   - paymentMethodName: 要新增費用的付款方式名稱
    ///   - state: 目前的表單狀態，清除預檢原因並寫入新費用草稿
    /// - Returns: 沒有後續效果，回傳 `.none`
    func addPaymentFee(paymentMethodName: String, state: inout State) -> Effect<Action> {
        state.problem = nil
        guard let option = state.paymentFeeOptions(
            paymentMethodName: paymentMethodName,
            current: nil
        ).first else {
            return .none
        }
        state.updatePaymentFees(of: paymentMethodName) {
            $0.append(OrderSourceFeeDraft(defaultFor: option))
        }
        return .none
    }
}
