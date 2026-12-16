//
//  PaymentMethodManagementFeature+Destination.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/17.
//

import ComposableArchitecture
import Foundation

// MARK: - Nested Types

extension PaymentMethodManagementFeature {

    /// 付款方式管理畫面可呈現的表單與 alert
    @Reducer
    enum Destination {

        /// 新增付款方式表單
        ///
        /// - Parameter feature: 負責驗證新增名稱與旗標的 Feature
        case add(LookupAddFormFeature)

        /// 付款方式管理畫面的 alert
        ///
        /// - Parameter alert: 要呈現的 alert 內容
        @ReducerCaseIgnored case alert(AlertState<Alert>)

        /// 編輯付款方式表單
        ///
        /// - Parameter feature: 負責驗證付款方式輸入的 Feature
        case editPaymentMethod(PaymentMethodEditFormFeature)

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

            /// 付款方式編輯表單事件
            ///
            /// - Parameter action: 付款方式編輯表單的事件
            case editPaymentMethod(PaymentMethodEditFormFeature.Action)
        }

        /// 付款方式管理 alert 可執行的動作
        @CasePathable
        enum Alert: Equatable {

            /// 確認刪除付款方式
            ///
            /// - Parameter name: 要刪除的付款方式名稱
            case confirmDelete(name: String)

            /// 確認套用付款方式旗標
            case confirmPaymentMethodEdit

            /// 取消付款方式更正
            case cancelPaymentMethodEdit
        }
    }
}

// MARK: - Internal Method

extension PaymentMethodManagementFeature.Destination.State {

    /// 建立刪除付款方式的確認 alert
    ///
    /// - Parameter name: 要刪除的付款方式名稱
    /// - Returns: 包含刪除確認 alert 的 Destination state
    static func deleteConfirmation(name: String) -> Self {
        .alert(
            LookupAlerts.deleteConfirmation(name: name, confirmAction: .confirmDelete(name: name))
        )
    }

    /// 建立付款方式更正的回溯確認 alert
    ///
    /// - Parameter affectedOrderCount: 會重新計算的既有訂單筆數
    /// - Returns: 包含付款方式更正確認 alert 的 Destination state
    static func retroactiveConfirmation(affectedOrderCount: Int) -> Self {
        .alert(
            AlertState<PaymentMethodManagementFeature.Destination.Alert> {
                TextState("orders.lookup.label.correctPaymentMethod")
            } actions: {
                ButtonState(role: .destructive, action: .confirmPaymentMethodEdit) {
                    TextState("orders.detail.label.confirmCorrection")
                }
                ButtonState(role: .cancel, action: .cancelPaymentMethodEdit) {
                    TextState("common.action.cancel")
                }
            } message: {
                TextState(
                    LocalizedStringResource(
                        "orders.lookup.message.confirmRecalculateNotice",
                        defaultValue: "\(affectedOrderCount)"
                    )
                )
            }
        )
    }
}

// MARK: - Equatable

extension PaymentMethodManagementFeature.Destination.State: Equatable {}
