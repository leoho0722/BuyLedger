//
//  OrdersPresentationFeatureTransitionTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/9.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrdersPresentationFeature` 的單元測試，以 TestStore 逐步驗證表單關閉、通知暫存與合併確認的轉場
@MainActor
struct OrdersPresentationFeatureTransitionTests {

    // MARK: - Properties

    /// 來源為 A 與 B 的合併後訂單，供轉場輸入與通知內容比對
    private let mergedOrder = LedgerOrder.fixture(
        customer: LedgerCustomer(name: "測試客戶", initials: "TC", tier: .regular),
        status: .confirmed,
        currency: .twd,
        date: TestEnvironment.fixedNow,
        items: [],
        itemCost: 0,
        domesticShipping: 0,
        internationalShipping: 0,
        foreignDomesticShipping: 0,
        chargedAmount: 0,
        cardlessDeductionAmount: 0,
        cardlessSupplementAmount: 0,
        orderSource: "測試來源",
        categories: [],
        paymentMethod: "測試付款方式",
        notes: "",
        reconciliationStatus: "",
        campaignNames: [],
        paymentReceiptStatus: .pending,
        photos: [],
        mergedSourceIDs: ["A", "B"]
    )

    /// 計算合併結果時的來源訂單 A 與 B
    private let mergeSources = [
        LedgerOrder.fixture(id: "A"),
        LedgerOrder.fixture(id: "B"),
    ]

    /// 驗證表單 sheet 被關閉時，`destination` 清空並把 `isFormClosing` 標為 `true`
    @Test
    func destination_表單關閉_清空目的地並標記關閉中() async {
        // Given
        let initial = OrdersPresentationFeatureTestSupport.makeState(
            destination: .edit(OrdersPresentationFeatureTestSupport.editState())
        )
        let store = TestStore(initialState: initial) {
            OrdersPresentationFeature()
        }

        // When
        await store.send(.destination(.dismiss)) {
            $0.destination = nil
            $0.queue.isFormClosing = true
        }

        // Then
        #expect(store.state.destination == nil)
        #expect(store.state.queue.isFormClosing)
    }

    /// 驗證關閉失敗通知會清空 `notice`，表單的關閉旗標維持 `false`
    @Test
    func notice_提示關閉_只清空通知() async {
        // Given
        var initial = OrdersPresentationFeature.State()
        initial.notice = OrdersPresentationFeatureTestSupport.failureNotice("寫入失敗")
        let store = TestStore(initialState: initial) {
            OrdersPresentationFeature()
        }

        // When
        await store.send(.notice(.dismiss)) {
            $0.notice = nil
        }

        // Then
        #expect(store.state.notice == nil)
        #expect(store.state.queue.isFormClosing == false)
    }

    /// 驗證刪除確認關閉後，暫存通知設進獨立狀態並清除暫存
    @Test
    func destination_刪除確認關閉_釋出暫存通知() async {
        // Given
        let notice = OrdersPresentationFeatureTestSupport.failureNotice("寫入失敗")
        var initial = OrdersPresentationFeature.State()
        initial.destination = .alert(
            OrdersPresentationFeatureTestSupport.deletionConfirmation(
                orderID: "A",
                customerName: "甲"
            )
        )
        initial.queue.pendingNotice = notice
        let store = TestStore(initialState: initial) {
            OrdersPresentationFeature()
        }

        // When
        await store.send(.destination(.dismiss)) {
            $0.destination = nil
            $0.queue.pendingNotice = nil
            $0.notice = notice
        }

        // Then
        #expect(store.state.notice == notice)
        #expect(store.state.queue.isFormClosing == false)
    }

    /// 驗證表單開啟中收到通知時，通知存入 `pendingNotice`，`destination` 的表單維持開啟
    @Test
    func noticeRequested_表單開啟中_暫存通知且表單維持開啟() async {
        // Given
        let notice = OrdersPresentationFeatureTestSupport.failureNotice("寫入失敗")
        let form = OrdersPresentationFeature.Destination.State.edit(
            OrdersPresentationFeatureTestSupport.editState()
        )
        let initial = OrdersPresentationFeatureTestSupport.makeState(destination: form)
        let store = TestStore(initialState: initial) {
            OrdersPresentationFeature()
        }

        // When
        await store.send(.noticeRequested(notice)) {
            $0.queue.pendingNotice = notice
        }

        // Then
        #expect(store.state.destination == form)
    }

    /// 驗證合併候選表單開啟中收到通知時，通知存入 `pendingNotice`，不覆蓋候選表單
    @Test
    func noticeRequested_合併候選開啟中_暫存通知且表單維持開啟() async {
        // Given
        let notice = OrdersPresentationFeatureTestSupport.failureNotice("寫入失敗")
        let merge = OrdersPresentationFeatureTestSupport.mergeDestination()
        let initial = OrdersPresentationFeatureTestSupport.makeState(destination: merge)
        let store = TestStore(initialState: initial) {
            OrdersPresentationFeature()
        }

        // When
        await store.send(.noticeRequested(notice)) {
            $0.queue.pendingNotice = notice
        }

        // Then
        #expect(store.state.destination == merge)
    }

    /// 驗證暫存通知已有一則時再收到新通知，新通知取代舊的「第一則失敗」，`pendingNotice` 只留最新一則
    @Test
    func noticeRequested_表單開啟中已有暫存_只保留最新一則() async {
        // Given
        let second = OrdersPresentationFeatureTestSupport.failureNotice("第二則失敗")
        let initial = OrdersPresentationFeatureTestSupport.makeState(
            destination: .edit(OrdersPresentationFeatureTestSupport.editState()),
            queue: OrdersPresentationQueue(
                pendingNotice: OrdersPresentationFeatureTestSupport.failureNotice("第一則失敗")
            )
        )
        let store = TestStore(initialState: initial) {
            OrdersPresentationFeature()
        }

        // When
        await store.send(.noticeRequested(second)) {
            $0.queue.pendingNotice = second
        }

        // Then
        #expect(store.state.queue.pendingNotice == second)
    }

    /// 驗證表單關閉中收到通知時，通知存入 `pendingNotice`，`destination` 維持 `nil`，表單仍標為關閉中
    @Test
    func noticeRequested_表單關閉中_暫存通知且目的地維持清空() async {
        // Given
        let notice = OrdersPresentationFeatureTestSupport.failureNotice("寫入失敗")
        let initial = OrdersPresentationFeatureTestSupport.makeState(
            queue: OrdersPresentationQueue(isFormClosing: true)
        )
        let store = TestStore(initialState: initial) {
            OrdersPresentationFeature()
        }

        // When
        await store.send(.noticeRequested(notice)) {
            $0.queue.pendingNotice = notice
        }

        // Then
        #expect(store.state.destination == nil)
        #expect(store.state.queue.isFormClosing)
    }

    /// 驗證沒有表單且沒有等候中的轉場時，收到通知直接設為 `notice`，`pendingNotice` 不留下
    @Test
    func noticeRequested_無表單_直接呈現通知() async {
        // Given
        let notice = OrdersPresentationFeatureTestSupport.failureNotice("寫入失敗")
        let store = TestStore(initialState: OrdersPresentationFeatureTestSupport.makeState()) {
            OrdersPresentationFeature()
        }

        // When
        await store.send(.noticeRequested(notice)) {
            $0.notice = notice
        }

        // Then
        #expect(store.state.queue.pendingNotice == nil)
    }

    /// 驗證已有寫入失敗通知時，第二次失敗不替換目前通知或寫入暫存
    @Test
    func noticeRequested_通知顯示中收到新通知_保留原通知() async {
        // Given
        let first = OrdersPresentationFeatureTestSupport.failureNotice("第一則失敗")
        let second = OrdersPresentationFeatureTestSupport.failureNotice("第二則失敗")
        var initial = OrdersPresentationFeature.State()
        initial.notice = first
        let store = TestStore(initialState: initial) {
            OrdersPresentationFeature()
        }

        // When
        await store.send(.noticeRequested(second))

        // Then
        #expect(store.state.notice == first)
        #expect(store.state.queue.pendingNotice == nil)
    }

    /// 驗證刪除確認開啟中收到寫入失敗時，保留確認框並暫存通知
    @Test
    func noticeRequested_刪除確認開啟中_保留確認並暫存通知() async {
        // Given
        let confirmation: OrdersPresentationFeature.Destination.State = .alert(
            OrdersPresentationFeatureTestSupport.deletionConfirmation(
                orderID: "A",
                customerName: "甲"
            )
        )
        let notice = OrdersPresentationFeatureTestSupport.failureNotice("寫入失敗")
        let initial = OrdersPresentationFeatureTestSupport.makeState(destination: confirmation)
        let store = TestStore(initialState: initial) {
            OrdersPresentationFeature()
        }

        // When
        await store.send(.noticeRequested(notice)) {
            $0.queue.pendingNotice = notice
        }

        // Then
        #expect(store.state.destination == confirmation)
    }

    /// 驗證合併候選完成時清空目的地、標記表單關閉中並等待合併確認，500ms 後送出確認通知
    @Test
    func mergeCandidateCompleted_合併候選完成_清空目的地並於500ms後送出確認() async {
        // Given
        let clock = TestClock()
        let initial = OrdersPresentationFeatureTestSupport.makeState(
            destination: OrdersPresentationFeatureTestSupport.mergeDestination()
        )
        let store = TestStore(initialState: initial) {
            OrdersPresentationFeature()
        } withDependencies: {
            $0.continuousClock = clock
        }

        // When
        await store.send(
            .mergeCandidateCompleted(merged: mergedOrder, sources: mergeSources, keptPhotos: [])
        ) {
            $0.destination = nil
            $0.queue.isFormClosing = true
            $0.queue.isAwaitingMergeConfirmation = true
        }

        // Then
        await clock.advance(by: .milliseconds(500))
        await store.receive(
            \.delegate,
            .mergeConfirmationDue(merged: mergedOrder, sources: mergeSources, keptPhotos: [])
        )
        await store.finish()
    }

    /// 驗證 500ms 以前收到通知時先存入 `pendingNotice`，合併確認要等 500ms 到達才送出
    @Test
    func noticeRequested_500ms前到達的通知_暫存且確認尚未送出() async {
        // Given
        let clock = TestClock()
        let notice = OrdersPresentationFeatureTestSupport.failureNotice("延遲期間失敗")
        let initial = OrdersPresentationFeatureTestSupport.makeState(
            destination: OrdersPresentationFeatureTestSupport.mergeDestination()
        )
        let store = TestStore(initialState: initial) {
            OrdersPresentationFeature()
        } withDependencies: {
            $0.continuousClock = clock
        }
        await store.send(
            .mergeCandidateCompleted(merged: mergedOrder, sources: mergeSources, keptPhotos: [])
        ) {
            $0.destination = nil
            $0.queue.isFormClosing = true
            $0.queue.isAwaitingMergeConfirmation = true
        }

        // When
        await store.send(.noticeRequested(notice)) {
            $0.queue.pendingNotice = notice
        }

        // Then
        await clock.advance(by: .milliseconds(500))
        await store.receive(
            \.delegate,
            .mergeConfirmationDue(merged: mergedOrder, sources: mergeSources, keptPhotos: [])
        )
        await store.finish()
    }
}
