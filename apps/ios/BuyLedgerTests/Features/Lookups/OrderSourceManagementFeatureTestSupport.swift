//
//  OrderSourceManagementFeatureTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import ComposableArchitecture
import Foundation

@testable import BuyLedger

/// 訂單來源管理測試共用的提示工廠，組出刪除確認與操作失敗的 alert
enum OrderSourceManagementFeatureTestSupport {}

// MARK: - Internal Method

extension OrderSourceManagementFeatureTestSupport {

    /// 依正式畫面的標題、按鈕與文案組出刪除確認 alert，不借用被測程式的產生結果當預期值
    ///
    /// - Parameter name: 要刪除的主檔名稱
    /// - Returns: 含刪除確認 alert 的 `Destination.State`
    static func deleteConfirmationAlert(
        name: String
    ) -> OrderSourceManagementFeature.Destination.State {
        .alert(
            AlertState<OrderSourceManagementFeature.Destination.Alert> {
                TextState("orders.detail.label.deleteItem")
            } actions: {
                ButtonState(role: .destructive, action: .confirmDelete(name: name)) {
                    TextState("common.action.button.delete")
                }
                ButtonState(role: .cancel) {
                    TextState("common.action.cancel")
                }
            } message: {
                TextState(
                    LocalizedStringResource(
                        "orders.lookup.message.deleteUndoneNotice",
                        defaultValue: "\(name)"
                    )
                )
            }
        )
    }

    /// 依正式畫面的標題、按鈕與文案組出操作失敗通知，不借用被測程式的產生結果當預期值
    ///
    /// - Parameter message: 主檔操作失敗文案
    /// - Returns: 含操作失敗通知的 `AlertState`
    static func writeFailureAlert(
        message: LocalizedStringResource
    ) -> AlertState<OrderSourceManagementFeature.Destination.Alert> {
        AlertState<OrderSourceManagementFeature.Destination.Alert> {
            TextState("orders.list.label.operationFailed")
        } actions: {
            ButtonState(role: .cancel) {
                TextState("orders.merge.label.ok")
            }
        } message: {
            TextState(message)
        }
    }
}
