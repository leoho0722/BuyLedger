//
//  OrdersPresentationFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/9.
//

import ComposableArchitecture
import SwiftUI

/// 訂單呈現子 Feature，管理表單、alert、一次性通知與合併轉場，本身不持有 View
@Reducer
struct OrdersPresentationFeature {

    // MARK: - State

    /// 呈現子層的目的地與一次性通知佇列
    @ObservableState
    struct State: Equatable {

        /// 目前呈現的表單或 alert，同一時間只有一個目的地
        @Presents var destination: Destination.State?

        /// 由獨立 alert 呈現的一次性失敗通知
        @Presents var notice: AlertState<Destination.Alert>?

        /// sheet 關閉與合併轉場期間的一次性通知佇列
        var queue = OrdersPresentationQueue()

        /// 是否沒有任何呈現，也不在合併轉場中
        var isIdle: Bool {
            destination == nil && notice == nil && !queue.isAwaitingMergeConfirmation
        }

        /// 呈現中與等待呈現的目的地持有的共用 Store，依呈現順序
        ///
        /// - Parameter embed: 把呈現子層的事件包成父層事件
        /// - Returns: 目前持有的共用 Store
        func sharedStores<ParentAction: SendableMetatype>(
            embed: @escaping @MainActor (_ action: Action) -> ParentAction
        ) -> [SharedStoreEntry<ParentAction>] {
            [destination, queue.pendingMergeConfirmation].compactMap { destination in
                destination?.sharedStore(embed: embed)
            }
        }

        /// 同一次更新內直接呈現表單或 alert，不經佇列
        ///
        /// - Parameter destination: 要呈現的目的地
        mutating func present(_ destination: Destination.State) {
            self.destination = destination
        }

        /// 表單關閉動畫完成後，依佇列先呈現就緒的合併確認，其次取出暫存通知
        mutating func finishFormClosing() {
            var currentDestination = destination
            var currentNotice = notice
            queue.finishFormClosing(into: &currentDestination, presenting: &currentNotice)
            destination = currentDestination
            notice = currentNotice
        }

        /// 呈現合併候選完成後的確認表單，等候選關閉後才呈現
        ///
        /// - Parameter confirmation: 已建立的合併確認表單
        mutating func presentMergeConfirmation(_ confirmation: Destination.State) {
            var current = destination
            queue.presentMergeConfirmation(confirmation, in: &current)
            destination = current
        }

        /// 套用訂單寫入結果，刪除正在編輯的訂單時關閉表單
        ///
        /// - Parameter outcome: 寫入子層的結果計畫
        mutating func apply(_ outcome: OrdersWriteOutcome) {
            if let id = outcome.closesEditOf,
               let original = destination?.edit?.original,
               original.id == id {
                destination = nil
                queue.beginFormClosing()
            }
        }

        /// 主檔新增成功時套用到來源表單，失敗時沿呈現佇列回報通知
        ///
        /// - Parameters:
        ///   - request: 保留發起表單識別值的新增請求
        ///   - isStored: 是否寫入成功
        ///   - catalog: 寫入成功後容器讀到的主檔目錄，來源表單由主檔衍生的選項整份改用它
        /// - Returns: 寫入失敗時送出一次性通知，成功時不送出事件
        mutating func applyOptionAddition(
            _ request: LookupAdditionRequest,
            isStored: Bool,
            catalog: LookupCatalog
        ) -> Effect<Action> {
            if !isStored {
                let message = OrderWriteOperations.Failure.option(request.kind).message
                let notice = OrdersPresentationFeature.writeFailureNotice(TextState(message))
                return .send(.noticeRequested(notice))
            }
            guard destination?.edit?.id == request.id else {
                return .none
            }
            destination?.modify(\.edit) {
                $0.applyAddedOption(request, catalog: catalog)
            }
            return .none
        }
    }

    // MARK: - Action

    /// 呈現子層的事件，依來源分成父層委派、目的地事件與內部事件
    enum Action {

        /// 交給父層處理的意圖，本層收到後不做事
        ///
        /// - Parameter action: 要交給容器的意圖
        case delegate(Delegate)

        /// AI 摘要要求關閉，已經關閉或改成其他呈現時沒有作用
        case aiSummaryCloseRequested

        /// 表單與 alert 的呈現、關閉與目的地內部事件
        ///
        /// - Parameter action: 目的地內部事件或關閉事件
        case destination(PresentationAction<Destination.Action>)

        /// 獨立通知的呈現與關閉事件
        ///
        /// - Parameter action: 通知的呈現或關閉事件
        case notice(PresentationAction<Destination.Alert>)

        /// 容器算好合併後的訂單後啟動轉場，500ms 後送出合併確認
        ///
        /// - Parameters:
        ///   - merged: 合併後的訂單
        ///   - sources: 計算 `merged` 時的來源訂單，主訂單在前
        ///   - keptPhotos: 保留的照片資料
        case mergeCandidateCompleted(
            merged: LedgerOrder,
            sources: [LedgerOrder],
            keptPhotos: [Data]
        )

        /// 寫入失敗等一次性通知，等目前目的地關閉後才呈現
        ///
        /// - Parameter notice: 要呈現的通知
        case noticeRequested(AlertState<Destination.Alert>)

        /// 呈現子層交給容器的意圖
        @CasePathable
        enum Delegate: Equatable {

            /// 表單請求存檔，容器轉交寫入子層
            ///
            /// - Parameter edit: 送出存檔時的表單狀態
            case saveRequested(OrderEditFeature.State)

            /// 表單請求新增主檔選項，容器經根功能轉交主檔端
            ///
            /// - Parameter request: 新增選項的請求；付款方式帶目前的訂單來源名稱
            case optionAddRequested(LookupAdditionRequest)

            /// 使用者確認刪除指定訂單
            ///
            /// - Parameter id: 要刪除的訂單識別值
            case deleteConfirmed(LedgerOrder.ID)

            /// 要求開啟設定頁以啟用 AI 商品明細總結
            case aiSettingsRequested

            /// 合併候選選取完成，容器需計算合併草稿
            ///
            /// - Parameters:
            ///   - primary: 主訂單
            ///   - secondary: 副訂單
            ///   - keptPhotos: 保留的照片資料
            case mergeCandidatesCompleted(primary: LedgerOrder, secondary: LedgerOrder, keptPhotos: [Data])

            /// 合併轉場結束，容器需建立合併確認表單
            ///
            /// - Parameters:
            ///   - merged: 合併後的訂單
            ///   - sources: 計算 `merged` 時的來源訂單，主訂單在前
            ///   - keptPhotos: 保留的照片資料
            case mergeConfirmationDue(
                merged: LedgerOrder,
                sources: [LedgerOrder],
                keptPhotos: [Data]
            )
        }
    }

    // MARK: - Dependencies

    /// 合併轉場的 500ms 延遲時脈，測試可注入 immediate clock
    @Dependency(\.continuousClock) private var clock

    // MARK: - Body

    /// 組合目的地與事件處理，本層自己的邏輯放在 `core(state:action:)`
    var body: some ReducerOf<Self> {
        Reduce(core)
            .ifLet(\.$destination, action: \.destination)
            .ifLet(\.$notice, action: \.notice)
        Reduce(releasePendingNotice)
    }
}

// MARK: - Internal Method

extension OrdersPresentationFeature {

    /// 建立一次性寫入失敗通知，供訂單與表單主檔寫入失敗共用
    ///
    /// - Parameter message: 已本地化的失敗原因
    /// - Returns: 只有「知道了」按鈕的通知
    static func writeFailureNotice(_ message: TextState) -> AlertState<Destination.Alert> {
        AlertState {
            TextState("orders.list.label.operationFailed")
        } actions: {
            ButtonState(role: .cancel) {
                TextState("orders.merge.label.ok")
            }
        } message: {
            message
        }
    }
}

// MARK: - Private Method

private extension OrdersPresentationFeature {

    /// 依收到的 Action 更新呈現狀態，並回傳要執行的 Effect
    ///
    /// - Parameters:
    ///   - state: 呈現子層的狀態，直接就地修改
    ///   - action: 這次收到的事件
    /// - Returns: 接下來要執行的 Effect，沒有就回 `.none`
    func core(state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case .delegate:
            return .none

        case .aiSummaryCloseRequested:
            // 移除元素時補送的要求到達時，摘要已經關閉，也可能已經改成其他呈現
            guard case .aiSummary? = state.destination else {
                return .none
            }
            state.queue.markFormClosing(dismissing: state.destination)
            state.destination = nil
            return .none

        case .destination(.dismiss):
            state.queue.markFormClosing(dismissing: state.destination)
            return .none

        case .destination(.presented(.aiSummary(.delegate(let output)))):
            return .send(Self.action(forAISummary: output))

        case .destination(.presented(.edit(.delegate(.saveRequested)))):
            guard let edit = state.destination?.edit else {
                return .none
            }
            return .send(.delegate(.saveRequested(edit)))

        case .destination(.presented(.edit(.delegate(.addOptionRequested(
            let kind,
            let name,
            let flags
        ))))):
            guard let edit = state.destination?.edit else {
                return .none
            }
            let request = LookupAdditionRequest(
                id: edit.id,
                kind: kind,
                name: name,
                flags: flags,
                orderSourceName: kind == .paymentMethod ? edit.draft.orderSource : nil
            )
            return .send(.delegate(.optionAddRequested(request)))

        case .destination(.presented(.merge(.delegate(.completed(
            let primary,
            let secondary,
            let keptPhotos
        ))))):
            return .send(
                .delegate(
                    .mergeCandidatesCompleted(
                        primary: primary,
                        secondary: secondary,
                        keptPhotos: keptPhotos
                    )
                )
            )

        case .destination(.presented(.alert(.confirmDelete(let id)))):
            return .send(.delegate(.deleteConfirmed(id)))

        case .destination(.presented(.alert(.goToAISettings))):
            return .send(.delegate(.aiSettingsRequested))

        case .destination:
            return .none

        case .notice:
            return .none

        case .mergeCandidateCompleted(let merged, let sources, let keptPhotos):
            state.destination = nil
            state.queue.beginMergeTransition()
            return .run { [clock] send in
                do {
                    try await clock.sleep(for: .milliseconds(500))
                } catch {
                    return
                }
                await send(
                    .delegate(
                        .mergeConfirmationDue(
                            merged: merged,
                            sources: sources,
                            keptPhotos: keptPhotos
                        )
                    )
                )
            }

        case .noticeRequested(let notice):
            var currentNotice = state.notice
            state.queue.present(notice, while: state.destination, into: &currentNotice)
            state.notice = currentNotice
            return .none
        }
    }

    /// 在確認框被清空後，釋出可呈現的暫存通知
    ///
    /// - Parameters:
    ///   - state: 目的地與通知已處理後的呈現狀態
    ///   - action: 觸發此更新的事件
    /// - Returns: 只更新呈現狀態，回傳 `.none`
    func releasePendingNotice(state: inout State, action: Action) -> Effect<Action> {
        var currentNotice = state.notice
        state.queue.presentPendingNotice(while: state.destination, into: &currentNotice)
        if currentNotice != state.notice {
            state.notice = currentNotice
        }
        return .none
    }
}
