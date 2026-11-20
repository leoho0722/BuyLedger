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

    /// 建立主檔管理畫面的一次性通知，寫入失敗與費用項目的拒絕共用同一個標題與確認鈕
    ///
    /// - Parameter notice: 通知的種類與原因
    /// - Returns: 只有確認鈕的通知
    static func notice<Action>(_ notice: LookupNotice) -> AlertState<Action> {
        AlertState<Action> {
            TextState("orders.list.label.operationFailed")
        } actions: {
            ButtonState(role: .cancel) {
                TextState("orders.merge.label.ok")
            }
        } message: {
            switch notice {
            case .add:
                TextState("orders.lookup.message.itemAddedTry")

            case .delete:
                TextState("orders.lookup.message.itemDeletedTry")

            case .rename:
                TextState("orders.lookup.message.itemRenamedTry")

            case .paymentMethodEdit:
                TextState("orders.lookup.message.paymentMethodEdit")

            case .feeItemUpdate:
                TextState("orders.lookup.message.feeItemUpdatedTry")

            case .feeItemRejected(let rejection):
                TextState(rejection.message)

            case .orderSourceUpdate:
                TextState("orders.lookup.message.orderSourceUpdatedTry")

            case .orderSourceRejected(let rejection):
                TextState(rejection.message)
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
