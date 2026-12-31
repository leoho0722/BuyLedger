//
//  OrdersCoordinatorPromptTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Testing

@testable import BuyLedger

/// `OrdersCoordinator` 確認框、通知與 AI 摘要何時呈現的單元測試
@MainActor
@Suite(.timeLimit(.hangLimit))
struct OrdersCoordinatorPromptTests {

    /// 資料可以使用的訂單分頁
    private let environment = OrdersCoordinatorTestEnvironment()

    /// 驗證 sheet 開著與關閉動畫期間都不呈現通知，動畫結束後才出現
    @Test("通知等 sheet 的關閉動畫結束才出現")
    func alertPlan_sheet開著時有通知_關閉動畫結束後才出現() throws {
        // Given
        coordinator.present(.edit(environment.newOrder))
        let handle = try #require(environment.stores.orderEdit.stores.first).handle
        environment.listStore.viewStateOnIntent = .makeSample(notice: .deleteFailed)
        coordinator.sendToList(OrderListIntent.RetryRequested.shared)

        // When
        let planWhilePresented = coordinator.alertPlan
        coordinator.receive(.edit(.closeRequested, from: handle.id))
        let planWhileClosing = coordinator.alertPlan
        coordinator.sheetDidDismiss()

        // Then
        #expect(planWhilePresented == .empty)
        #expect(planWhileClosing == .empty)
        #expect(coordinator.alertPlan == .notifyingFromList(.deleteFailed))
    }

    /// 驗證合併候選換成確認表單的期間，通知不會搶先出現
    @Test("合併候選換成確認表單的期間不呈現通知")
    func alertPlan_合併換成確認表單的期間_不呈現通知() throws {
        // Given
        environment.listStore.viewStateOnIntent = .makeSample(notice: .statusUpdateFailed)
        coordinator.present(.merge(primaryID: environment.firstOrderID))
        let handle = try #require(environment.stores.orderMerge.stores.first).handle
        coordinator.sendToList(OrderListIntent.RetryRequested.shared)

        // When
        coordinator.receive(
            .merge(.sourcesSelected(seed: environment.confirmingMerge()), from: handle.id)
        )
        let planWhileClosing = coordinator.alertPlan
        coordinator.sheetDidDismiss()

        // Then
        #expect(planWhileClosing == .empty)
        #expect(coordinator.sheet != nil)
        #expect(coordinator.alertPlan == .empty)
    }

    /// 驗證篩選面板的關閉動畫結束之前不呈現通知
    @Test("通知等篩選面板的關閉動畫結束才出現")
    func alertPlan_篩選面板關閉中_動畫結束後才出現() {
        // Given
        environment.listStore.viewStateOnIntent = .makeSample(
            filterSheet: OrderFilterPreviewFixtures().makeSheet()
        )
        coordinator.sendToList(OrderListIntent.FilterSheetTapped.shared)
        environment.listStore.viewStateOnIntent = .makeSample(notice: .deleteFailed)
        coordinator.sendToList(OrderListIntent.RetryRequested.shared)

        // When
        let planWhileClosing = coordinator.alertPlan
        coordinator.listSheetDidDismiss()

        // Then
        #expect(planWhileClosing == .empty)
        #expect(coordinator.alertPlan == .notifyingFromList(.deleteFailed))
    }

    /// 驗證詳情離開後告知的事只留第一則，看過之後才接受下一則
    @Test("詳情離開後的通知不會被後來的換掉")
    func receive_還沒看過前一則_不換掉() throws {
        // Given
        coordinator.selectOrder(environment.firstOrderID)
        let handle = try #require(environment.stores.orderDetail.stores.first).handle
        coordinator.receive(.detail(.noticeRaised(.removedElsewhere), from: handle.id))
        coordinator.popToRoot()

        // When
        coordinator.receive(.detail(.noticeRaised(.deleteFailed), from: handle.id))
        let plan = coordinator.alertPlan
        coordinator.dismissClosedDetailNotice()

        // Then
        #expect(plan == .notifyingFromClosedDetail(.removedElsewhere))
        #expect(coordinator.alertPlan == .empty)
        #expect(!coordinator.isPresentingModal)
    }

    /// 驗證目前詳情的刪除確認由詳情的 Store 決定
    @Test("詳情要求確認刪除時呈現確認框")
    func alertPlan_詳情要確認刪除_呈現確認框() throws {
        // Given
        environment.stores.orderDetail.initialViewState = .makeSample(
            content: .loaded(.sample),
            isConfirmingDeletion: true
        )

        // When
        coordinator.selectOrder(environment.firstOrderID)

        // Then
        let message = try #require(environment.stores.orderDetail.initialViewState.deletionMessage)
        #expect(coordinator.alertPlan == .confirming(.detailDeletion(message: message)))
        #expect(coordinator.isPresentingModal)
    }

    /// 驗證開啟 AI 摘要時以要求的內容建立 Store
    @Test("要求 AI 摘要時以同樣的內容呈現")
    func receive_要求AI摘要_呈現摘要() {
        // When
        coordinator.receive(
            .list(
                .aiSummaryRequested(prompt: "請整理", providerID: "anthropic", chosenModel: "模型")
            )
        )

        // Then
        #expect(
            environment.stores.aiSummary.requests == [
                AISummaryStoreFactory.Request(
                    prompt: "請整理",
                    providerID: "anthropic",
                    chosenModel: "模型"
                ),
            ]
        )
        #expect(coordinator.sheet?.id == environment.stores.aiSummary.stores.first?.handle.id)
    }

    /// 驗證讀取偏好的期間出現確認框時放棄摘要，不蓋過確認框
    @Test("有確認框時放棄 AI 摘要")
    func receive_有確認框時要求AI摘要_放棄() {
        // Given
        environment.listStore.viewStateOnIntent = .makeSample(
            deleteConfirmation: OrderListDeleteConfirmation(orderID: "A1", customerName: "林書宇")
        )
        coordinator.sendToList(OrderListIntent.RetryRequested.shared)

        // When
        coordinator.receive(
            .list(
                .aiSummaryRequested(prompt: "請整理", providerID: "anthropic", chosenModel: "模型")
            )
        )

        // Then
        #expect(coordinator.sheet == nil)
        #expect(coordinator.queuedRequest == nil)
        #expect(environment.stores.aiSummary.requests.isEmpty)
    }

    /// 驗證離開訂單分頁之後才送達的 AI 摘要要求會放棄，回來時也不會突然出現
    @Test("離開訂單分頁之後送達的 AI 摘要要求會放棄")
    func tabSelected_離開期間要求AI摘要_不呈現() {
        // Given
        coordinator.tabDeselected()
        environment.listStore.outputsOnIntent = [
            .aiSummaryRequested(prompt: "請整理", providerID: "anthropic", chosenModel: "模型"),
        ]

        // When
        coordinator.tabSelected()

        // Then
        #expect(coordinator.sheet == nil)
        #expect(!coordinator.isPresentingModal)
        #expect(environment.stores.aiSummary.requests.isEmpty)
    }

    /// 驗證離開訂單分頁時同時送達的 AI 摘要要求也會放棄，不佔用其他分頁
    @Test("離開訂單分頁時送達的 AI 摘要要求會放棄")
    func tabDeselected_同時要求AI摘要_不佔用畫面() {
        // Given
        environment.listStore.outputsOnIntent = [
            .aiSummaryRequested(prompt: "請整理", providerID: "anthropic", chosenModel: "模型"),
        ]

        // When
        coordinator.tabDeselected()

        // Then
        #expect(coordinator.sheet == nil)
        #expect(!coordinator.isPresentingModal)
        #expect(environment.stores.aiSummary.requests.isEmpty)
    }

    /// 驗證往下滑關閉 AI 摘要時請 Store 關閉並移除
    @Test("往下滑關閉 AI 摘要時請 Store 關閉並移除")
    func dismissSheet_AI摘要_移除並關閉一次() throws {
        // Given
        coordinator.receive(
            .list(
                .aiSummaryRequested(prompt: "請整理", providerID: "anthropic", chosenModel: "模型")
            )
        )
        let store = try #require(environment.stores.aiSummary.stores.first)
        store.outputsOnIntent = [.closeRequested]

        // When
        coordinator.dismissSheet()

        // Then
        #expect(
            store.hasReceived([SharedPresentation.aisummary.AiSummaryIntent.CloseTapped.shared])
        )
        #expect(coordinator.sheet == nil)
        #expect(store.closeCount == 1)
    }

    /// 驗證 AI 摘要晚到的關閉要求不會關掉之後開啟的表單
    @Test("AI 摘要晚到的關閉要求不影響之後的表單")
    func receive_AI摘要晚到的關閉要求_不影響表單() throws {
        // Given
        coordinator.receive(
            .list(
                .aiSummaryRequested(prompt: "請整理", providerID: "anthropic", chosenModel: "模型")
            )
        )
        let summary = try #require(environment.stores.aiSummary.stores.first).handle
        coordinator.receive(.aiSummary(.closeRequested, from: summary.id))
        coordinator.sheetDidDismiss()
        coordinator.present(.edit(environment.newOrder))

        // When
        coordinator.receive(.aiSummary(.closeRequested, from: summary.id))

        // Then
        #expect(coordinator.sheet?.id == environment.stores.orderEdit.stores.first?.handle.id)
        #expect(environment.stores.orderEdit.closeCounts == [0])
    }

    /// 驗證清單要前往其他畫面時，交給根 Coordinator 決定
    @Test("清單的目的地交給根 Coordinator")
    func receive_清單要開啟表單_交給根Coordinator() {
        // When
        coordinator.receive(.list(.navigate(.orderForm(environment.newOrder))))

        // Then
        #expect(environment.destinations == [.orderForm(environment.newOrder)])
        #expect(coordinator.sheet == nil)
    }
}

// MARK: - Nested Types

private extension OrdersCoordinatorPromptTests {

    /// 清單收到的意圖
    typealias OrderListIntent = SharedPresentation.orderlist.OrderListIntent
}

// MARK: - Computed Properties

private extension OrdersCoordinatorPromptTests {

    /// 受測的 Coordinator
    var coordinator: OrdersCoordinator {
        environment.coordinator
    }
}
