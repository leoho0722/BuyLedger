//
//  FxStoreFactoryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Testing

@testable import BuyLedger

/// `FxStoreFactory` 的單元測試，涵蓋建立的 handle、焦點與 Preview 的固定資料
@MainActor
struct FxStoreFactoryTests {

    /// 驗證正式工廠建立的 handle 一開始就在讀取匯率，還沒有任何換算結果
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("正式工廠建立的 handle 一開始在讀取匯率")
    func make_共用資料庫_一開始在讀取匯率() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let factory = FxStoreFactory.live(environment: environment)

            // When
            let handle = factory.make()

            // Then
            #expect(handle.host.viewState.isLoading)
            #expect(handle.host.viewState.fromCurrencyCode == "KRW")
            #expect(handle.host.viewState.convertedTWD == nil)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證輸入金額後宿主立即是新值，焦點留在金額欄
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("輸入金額後立即更新而且焦點不動")
    func send_輸入金額_立即更新且焦點不動() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = FxStoreFactory.live(environment: environment).make()
            handle.host.focusedField = .amount

            // When
            handle.host.send(SharedPresentation.fx.FxIntent.AmountChanged(amount: "12.5"))

            // Then
            #expect(handle.host.viewState.amount == .literal("12.5"))
            #expect(handle.host.focusedField == .amount)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證開啟幣別選擇器時收起鍵盤，關閉選擇器後不會自己聚焦
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("開啟幣別選擇器時收起鍵盤")
    func send_開啟幣別選擇器_收起鍵盤() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = FxStoreFactory.live(environment: environment).make()
            handle.host.focusedField = .amount

            // When
            handle.host.send(SharedPresentation.fx.FxIntent.CurrencyPickerTapped.shared)
            let isPresented = handle.host.viewState.isCurrencyPickerPresented
            let focusWhilePresented = handle.host.focusedField
            handle.host.send(SharedPresentation.fx.FxIntent.PickerDismissed.shared)

            // Then
            #expect(isPresented)
            #expect(focusWhilePresented == nil)
            #expect(!handle.host.viewState.isCurrencyPickerPresented)
            #expect(handle.host.focusedField == nil)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證 Preview 的 handle 顯示固定內容，送出意圖沒有作用
    @Test("Preview 的 handle 顯示固定內容")
    func previewValue_固定資料_送出意圖沒有作用() {
        // Given
        let handle = FxStoreFactory.previewValue.make()

        // When
        handle.host.send(SharedPresentation.fx.FxIntent.AmountChanged(amount: "1"))

        // Then
        #expect(handle.host.viewState == FxViewState.sample)
        #expect(handle.close().isEmpty)
    }
}
