//
//  OrdersPresentationFeatureTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/9.
//

import ComposableArchitecture
import Foundation

@testable import BuyLedger

/// 提供訂單呈現測試共用的表單、通知與合併目的地
enum OrdersPresentationFeatureTestSupport {}

// MARK: - Internal Method

extension OrdersPresentationFeatureTestSupport {

    /// 建立訂單呈現功能的初始狀態，依需要指定目的地與暫存佇列
    ///
    /// - Parameters:
    ///   - destination: 初始目的地，`nil` 代表沒有表單或提示
    ///   - queue: 初始暫存佇列
    /// - Returns: 指定目的地與佇列的呈現狀態
    static func makeState(
        destination: OrdersPresentationFeature.Destination.State? = nil,
        queue: OrdersPresentationQueue = OrdersPresentationQueue()
    ) -> OrdersPresentationFeature.State {
        var state = OrdersPresentationFeature.State()
        state.destination = destination
        state.queue = queue
        return state
    }

    /// 建立新增或編輯訂單的表單狀態，表單識別值預設為 `UUID(0)`
    ///
    /// - Parameters:
    ///   - id: 表單識別值
    ///   - original: 要編輯的訂單，`nil` 代表新訂單
    /// - Returns: 固定日期的表單狀態
    static func editState(
        id: UUID = UUID(0),
        original: LedgerOrder? = nil
    ) -> OrderEditFeature.State {
        OrderEditFeature.State(original: original, id: id, currentDate: TestDependencies.fixedNow)
    }

    /// 建立寫入失敗的一次性提示，只有「知道了」按鈕
    ///
    /// - Parameter message: 提示的說明文字
    /// - Returns: 帶有指定說明的通知
    static func failureNotice(
        _ message: LocalizedStringResource
    ) -> AlertState<OrdersPresentationFeature.Destination.Alert> {
        AlertState {
            TextState("orders.list.label.operationFailed")
        } actions: {
            ButtonState(role: .cancel) {
                TextState("orders.merge.label.ok")
            }
        } message: {
            TextState(message)
        }
    }

    /// 建立 AI 商品明細總結未啟用的提示，提供關閉與前往設定兩個按鈕
    ///
    /// - Returns: 未啟用提示的 alert
    static func aiDisabledAlert() -> AlertState<OrdersPresentationFeature.Destination.Alert> {
        AlertState {
            TextState("orders.general.label.aiItemSummary")
        } actions: {
            ButtonState(role: .cancel) {
                TextState("common.action.label.close")
            }
            ButtonState(action: .goToAISettings) {
                TextState("orders.general.label.openSettings2")
            }
        } message: {
            TextState("orders.general.message.enableAiItem")
        }
    }

    /// 建立刪除訂單的確認 alert，確認按鈕帶著要刪除的訂單識別值
    ///
    /// - Parameters:
    ///   - orderID: 要刪除的訂單識別值
    ///   - customerName: 訂單的客戶名稱
    /// - Returns: 刪除確認 alert
    static func deletionConfirmation(
        orderID: LedgerOrder.ID,
        customerName: String
    ) -> AlertState<OrdersPresentationFeature.Destination.Alert> {
        AlertState {
            TextState("orders.detail.label.deleteOrder")
        } actions: {
            ButtonState(role: .destructive, action: .confirmDelete(orderID)) {
                TextState("common.action.button.delete")
            }
            ButtonState(role: .cancel) {
                TextState("common.action.cancel")
            }
        } message: {
            TextState(
                LocalizedStringResource(
                    "orders.detail.message.deleteUndoneNotice",
                    defaultValue: "\(customerName)"
                )
            )
        }
    }

    /// 建立合併候選表單的目的地，來源訂單為 A 與 B
    ///
    /// - Returns: 帶有合併候選狀態的目的地
    static func mergeDestination() -> OrdersPresentationFeature.Destination.State {
        let primary = LedgerOrder.fixture(id: "A")
        let secondary = LedgerOrder.fixture(id: "B")
        return withDependencies {
            $0.uuid = .constant(UUID(0))
        } operation: {
            .merge(
                OrderMergeFeature.State(
                    primary: primary,
                    orders: [primary, secondary],
                    dateContext: OrderDateContext(
                        now: TestDependencies.fixedNow,
                        calendar: TestDependencies.fixedCalendar
                    )
                )
            )
        }
    }
}
