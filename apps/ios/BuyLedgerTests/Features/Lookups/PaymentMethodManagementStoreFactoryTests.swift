//
//  PaymentMethodManagementStoreFactoryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Testing

@testable import BuyLedger

/// `PaymentMethodManagementStoreFactory` 的單元測試，涵蓋建立的 handle 與 Preview 的固定資料
@MainActor
struct PaymentMethodManagementStoreFactoryTests {

    /// 驗證正式工廠建立的 handle 一開始還沒讀到主檔也沒有失敗，送出意圖後畫面值立即更新
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("正式工廠建立的 handle 還沒讀到主檔，送出新增後立即開啟表單")
    func make_共用資料庫_送出新增後立即開啟表單() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = PaymentMethodManagementStoreFactory.live(environment: environment).make()
            let initial = handle.host.viewState

            // When
            handle.host.send(PaymentMethodManagementIntent.AddTapped.shared)
            handle.host.send(PaymentMethodManagementIntent.CardlessChanged(isOn: true))

            // Then
            #expect(initial == .makeSample(hasLoaded: false))
            #expect(
                handle.host.viewState.form
                    == .addition(.makeSample(isCardless: true, hasUnsavedChanges: true))
            )
            #expect(handle.close() == [])
        }
    }

    /// 驗證 Preview 的 handle 顯示固定的付款方式清單，送出意圖不改變內容
    @Test("Preview 的 handle 顯示固定清單")
    func previewValue_固定資料_送出意圖不改變內容() {
        // Given
        let handle = PaymentMethodManagementStoreFactory.previewValue.make()

        // When
        handle.host.send(PaymentMethodManagementIntent.AddTapped.shared)

        // Then
        #expect(handle.host.viewState == .sample)
        #expect(handle.close() == [])
    }
}

// MARK: - Nested Types

private extension PaymentMethodManagementStoreFactoryTests {

    /// 送給共用 Store 的意圖
    typealias PaymentMethodManagementIntent
        = SharedPresentation.lookups.paymentmethods.PaymentMethodManagementIntent
}
