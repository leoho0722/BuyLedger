//
//  FeeItemManagementFeature+Destination.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import ComposableArchitecture

// MARK: - Nested Types

extension FeeItemManagementFeature {

    /// 費用項目管理畫面可呈現的表單與確認框
    @Reducer
    enum Destination {

        /// 新增費用項目表單
        ///
        /// - Parameter feature: 負責預檢新增費用項目的表單
        case add(FeeItemEditFormFeature)

        /// 編輯費用項目表單
        ///
        /// - Parameter feature: 負責預檢編輯費用項目的表單
        case edit(FeeItemEditFormFeature)

        /// 費用項目管理畫面的確認框
        ///
        /// - Parameter alert: 要呈現的確認框內容
        @ReducerCaseIgnored case alert(AlertState<Alert>)

        /// Destination 可接收的子 Feature 與確認框動作
        @CasePathable
        enum Action {

            /// 新增表單事件
            ///
            /// - Parameter action: 新增表單的事件
            case add(FeeItemEditFormFeature.Action)

            /// 確認框按鈕事件
            ///
            /// - Parameter action: 確認框的選項
            case alert(Alert)

            /// 編輯表單事件
            ///
            /// - Parameter action: 編輯表單的事件
            case edit(FeeItemEditFormFeature.Action)
        }

        /// 費用項目管理確認框可執行的動作
        @CasePathable
        enum Alert: Equatable {

            /// 確認刪除費用項目
            ///
            /// - Parameter name: 要刪除的費用項目名稱
            case confirmDelete(name: String)
        }
    }
}

// MARK: - Internal Method

extension FeeItemManagementFeature.Destination.State {

    /// 建立刪除費用項目的確認 alert
    ///
    /// - Parameter name: 要刪除的費用項目名稱
    /// - Returns: 包含刪除確認 alert 的 Destination state
    static func deleteConfirmation(name: String) -> Self {
        .alert(
            LookupAlerts.deleteConfirmation(name: name, confirmAction: .confirmDelete(name: name))
        )
    }
}

// MARK: - Equatable

extension FeeItemManagementFeature.Destination.State: Equatable {}
