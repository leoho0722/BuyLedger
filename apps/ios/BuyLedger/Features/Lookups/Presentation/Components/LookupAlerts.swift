//
//  LookupAlerts.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/17.
//

import ComposableArchitecture
import Foundation

/// 各主檔管理畫面共用的 alert 內容
enum LookupAlerts {

}

// MARK: - Internal Method

extension LookupAlerts {

    /// 建立主檔寫入失敗的一次性通知
    ///
    /// - Parameter failure: 失敗的主檔操作
    /// - Returns: 只有確認鈕的失敗通知
    static func writeFailure<Action>(_ failure: LookupWriteFailure) -> AlertState<Action> {
        AlertState<Action> {
            TextState("orders.list.label.operationFailed")
        } actions: {
            ButtonState(role: .cancel) {
                TextState("orders.merge.label.ok")
            }
        } message: {
            switch failure {
            case .add:
                TextState("orders.lookup.message.itemAddedTry")

            case .delete:
                TextState("orders.lookup.message.itemDeletedTry")

            case .rename:
                TextState("orders.lookup.message.itemRenamedTry")

            case .paymentMethodEdit:
                TextState("orders.lookup.message.paymentMethodEdit")
            }
        }
    }

    /// 建立刪除主檔項目的確認 alert
    ///
    /// - Parameters:
    ///   - name: 要刪除的主檔名稱
    ///   - confirmAction: 按下刪除鈕時送出的事件
    /// - Returns: 含刪除與取消按鈕的確認 alert
    static func deleteConfirmation<Action>(
        name: String,
        confirmAction: Action
    ) -> AlertState<Action> {
        AlertState<Action> {
            TextState("orders.detail.label.deleteItem")
        } actions: {
            ButtonState(role: .destructive, action: confirmAction) {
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
    }
}
