//
//  OrderSourceManagementFeature+Destination.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import ComposableArchitecture

// MARK: - Nested Types

extension OrderSourceManagementFeature {

    /// 訂單來源管理畫面可呈現的表單與 alert
    @Reducer
    enum Destination {

        /// 新增訂單來源表單
        ///
        /// - Parameter feature: 負責驗證新增名稱的 Feature
        case add(LookupAddFormFeature)

        /// 訂單來源管理畫面的 alert
        ///
        /// - Parameter alert: 要呈現的 alert 內容
        @ReducerCaseIgnored case alert(AlertState<Alert>)

        /// 編輯訂單來源表單，包含名稱、訂單來源的費用與接受的付款方式
        ///
        /// - Parameter feature: 負責預檢與送出整份設定的 Feature
        case edit(OrderSourceEditFormFeature)

        /// Destination 可接收的子 Feature 與 alert action
        @CasePathable
        enum Action {

            /// 新增表單事件
            ///
            /// - Parameter action: 新增表單的事件
            case add(LookupAddFormFeature.Action)

            /// alert 按鈕事件
            ///
            /// - Parameter action: alert 的選項
            case alert(Alert)

            /// 編輯表單事件
            ///
            /// - Parameter action: 編輯表單的事件
            case edit(OrderSourceEditFormFeature.Action)
        }

        /// 訂單來源管理 alert 可執行的動作
        @CasePathable
        enum Alert: Equatable {

            /// 確認刪除訂單來源
            ///
            /// - Parameter name: 要刪除的訂單來源名稱
            case confirmDelete(name: String)
        }
    }
}

// MARK: - Internal Method

extension OrderSourceManagementFeature.Destination.State {

    /// 建立刪除訂單來源的確認 alert
    ///
    /// - Parameter name: 要刪除的訂單來源名稱
    /// - Returns: 包含刪除確認 alert 的 Destination state
    static func deleteConfirmation(name: String) -> Self {
        .alert(
            LookupAlerts.deleteConfirmation(name: name, confirmAction: .confirmDelete(name: name))
        )
    }
}

// MARK: - Equatable

extension OrderSourceManagementFeature.Destination.State: Equatable {}
