//
//  LookupManagementFeature+Destination.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/23.
//

import ComposableArchitecture

// MARK: - Nested Types

extension LookupManagementFeature {

    /// 主檔管理畫面可呈現的表單與 alert
    @Reducer
    enum Destination {

        /// 新增主檔表單
        ///
        /// - Parameter feature: 負責驗證新增名稱的 Feature
        case add(LookupAddFormFeature)

        /// 主檔管理畫面的 alert
        ///
        /// - Parameter alert: 要呈現的 alert 內容
        @ReducerCaseIgnored case alert(AlertState<Alert>)

        /// 改名表單
        ///
        /// - Parameter feature: 負責驗證新名稱的 Feature
        case rename(LookupRenameFormFeature)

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

            /// 改名表單事件
            ///
            /// - Parameter action: 改名表單的事件
            case rename(LookupRenameFormFeature.Action)
        }

        /// 主檔管理 alert 可執行的動作
        @CasePathable
        enum Alert: Equatable {

            /// 確認刪除主檔項目
            ///
            /// - Parameter name: 要刪除的主檔名稱
            case confirmDelete(name: String)
        }
    }
}

// MARK: - Internal Method

extension LookupManagementFeature.Destination.State {

    /// 建立刪除主檔項目的確認 alert
    ///
    /// - Parameter name: 要刪除的主檔名稱
    /// - Returns: 包含刪除確認 alert 的 Destination state
    static func deleteConfirmation(name: String) -> Self {
        .alert(
            LookupAlerts.deleteConfirmation(name: name, confirmAction: .confirmDelete(name: name))
        )
    }
}

// MARK: - Equatable

extension LookupManagementFeature.Destination.State: Equatable {}
