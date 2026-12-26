//
//  OrdersPresentationFeature+Destination.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/9.
//

import BuyLedgerSharedPresentation
import ComposableArchitecture
import Foundation

// MARK: - Nested Types

extension OrdersPresentationFeature {

    /// AI 商品明細摘要的呈現元素
    typealias AISummaryElement = SharedStoreElementFeature<
        AISummaryViewState,
        any SharedPresentation.aisummary.AiSummaryIntent,
        AISummaryViewOutput
    >

    /// 訂單呈現子 Feature 可呈現的三種 sheet 與共用 alert，同一時間只有一個目的地
    @Reducer
    enum Destination {

        /// 新增、編輯或合併確認表單
        ///
        /// - Parameter feature: 訂單草稿與表單驗證的 Feature
        case edit(OrderEditFeature)

        /// 合併候選與照片選擇表單
        ///
        /// - Parameter feature: 合併來源選擇的 Feature
        case merge(OrderMergeFeature)

        /// AI 商品明細摘要
        ///
        /// - Parameter feature: 持有 AI 摘要共用 Store 的元素
        case aiSummary(AISummaryElement)

        /// 確認刪除或 AI 摘要未啟用的 alert
        ///
        /// - Parameter alert: 要呈現的確認內容
        @ReducerCaseIgnored case alert(AlertState<Alert>)

        /// 子 Feature 與共用 alert 的事件
        @CasePathable
        enum Action {

            /// 訂單表單事件
            ///
            /// - Parameter action: 編輯與儲存草稿的事件
            case edit(OrderEditFeature.Action)

            /// 合併候選表單事件
            ///
            /// - Parameter action: 選擇合併來源的事件
            case merge(OrderMergeFeature.Action)

            /// AI 摘要事件
            ///
            /// - Parameter action: 摘要共用 Store 的輸出
            case aiSummary(AISummaryElement.Action)

            /// 共用 alert 的按鈕事件
            ///
            /// - Parameter action: 使用者選擇的按鈕
            case alert(Alert)
        }

        /// 確認刪除或 AI 未啟用 alert 可送出的按鈕動作
        @CasePathable
        enum Alert: Equatable {

            /// 確認刪除指定訂單
            ///
            /// - Parameter id: 要刪除的訂單識別值
            case confirmDelete(LedgerOrder.ID)

            /// 前往設定啟用 AI 商品明細摘要
            case goToAISettings
        }
    }
}

// MARK: - Internal Method

extension OrdersPresentationFeature {

    /// 把 AI 摘要的輸出轉成呈現子層的事件，收到 `.delegate` 與移除元素時補送都經過這裡
    ///
    /// - Parameter output: AI 摘要共用 Store 的輸出
    /// - Returns: 呈現子層的事件
    static func action(forAISummary output: AISummaryViewOutput) -> Action {
        switch output {
        case .closeRequested:
            .aiSummaryCloseRequested
        }
    }
}

extension OrdersPresentationFeature.Destination.State {

    /// 這個目的地持有的共用 Store，沒有持有時是 `nil`
    ///
    /// 逐一列出每種目的地，新增目的地時編譯器要求在此決定
    ///
    /// - Parameter embed: 把呈現子層的事件包成父層事件
    /// - Returns: 目的地持有的共用 Store
    func sharedStore<ParentAction: SendableMetatype>(
        embed: @escaping @MainActor (_ action: OrdersPresentationFeature.Action) -> ParentAction
    ) -> SharedStoreEntry<ParentAction>? {
        switch self {
        case .aiSummary(let element):
            SharedStoreEntry(element.handle) { output in
                embed(OrdersPresentationFeature.action(forAISummary: output))
            }

        case .alert, .edit, .merge:
            nil
        }
    }

    /// 建立 AI 商品明細摘要未啟用的說明與設定入口
    ///
    /// - Returns: 包含 AI 設定入口的目的地
    static func aiDisabled() -> Self {
        .alert(
            AlertState<OrdersPresentationFeature.Destination.Alert> {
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
        )
    }

    /// 建立刪除訂單前的確認 alert，清單與詳情共用
    ///
    /// - Parameter order: 要刪除的訂單
    /// - Returns: 帶有訂單識別值的刪除確認目的地
    static func deleteConfirmation(for order: LedgerOrder) -> Self {
        .alert(
            AlertState<OrdersPresentationFeature.Destination.Alert> {
                TextState("orders.detail.label.deleteOrder")
            } actions: {
                ButtonState(role: .destructive, action: .confirmDelete(order.id)) {
                    TextState("common.action.button.delete")
                }
                ButtonState(role: .cancel) {
                    TextState("common.action.cancel")
                }
            } message: {
                TextState(
                    LocalizedStringResource(
                        "orders.detail.message.deleteUndoneNotice",
                        defaultValue: "\(order.customer.name)"
                    )
                )
            }
        )
    }
}

// MARK: - Equatable

extension OrdersPresentationFeature.Destination.State: Equatable {}
