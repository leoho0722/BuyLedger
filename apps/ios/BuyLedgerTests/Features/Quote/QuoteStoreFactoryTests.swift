//
//  QuoteStoreFactoryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `QuoteStoreFactory` 的單元測試，涵蓋建立的 handle、連續輸入時的焦點與 Preview 的固定資料
@MainActor
struct QuoteStoreFactoryTests {

    /// 驗證正式工廠建立的 handle 一開始就在讀取匯率，還沒有報價結果
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("正式工廠建立的 handle 一開始在讀取匯率")
    func make_共用資料庫_一開始在讀取匯率() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let factory = QuoteStoreFactory.live(environment: environment)

            // When
            let handle = factory.make()

            // Then
            #expect(handle.host.viewState.isLoadingRates)
            #expect(handle.host.viewState.fromCurrencyCode == "KRW")
            #expect(handle.host.viewState.estimate == .rateUnavailable)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證每個金額欄輸入後宿主立即是新值，焦點留在正在輸入的欄位
    ///
    /// - Parameter field: 正在輸入的金額欄
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("輸入金額後立即更新而且焦點不動", arguments: [
        QuoteViewState.FocusedField.itemPrice,
        .foreignDomesticShipping,
        .domesticShippingTWD,
        .internationalShippingTWD,
        .targetMarginPercent,
    ])
    func send_輸入金額_立即更新且焦點不動(field: QuoteViewState.FocusedField) async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = QuoteStoreFactory.live(environment: environment).make()
            handle.host.focusedField = field

            // When
            handle.host.send(field.changeIntent(value: .literal("12.5")))

            // Then
            #expect(handle.host.viewState.value(of: field) == .literal("12.5"))
            #expect(handle.host.focusedField == field)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證換到下一欄之後，前一欄才寫入的值保留，焦點仍在下一欄
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("換欄後前一欄寫入的值保留，焦點在下一欄")
    func send_換欄後才寫入前一欄_焦點留在下一欄() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = QuoteStoreFactory.live(environment: environment).make()
            handle.host.focusedField = .itemPrice

            // When
            handle.host.focusedField = .foreignDomesticShipping
            handle.host.send(QuoteViewState.FocusedField.itemPrice.changeIntent(value: 1_000))

            // Then
            #expect(handle.host.viewState.itemPrice == 1_000)
            #expect(handle.host.focusedField == .foreignDomesticShipping)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證按下完成鍵收起鍵盤後金額保留，之後的寫入不會再聚焦
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("按下完成鍵後金額保留而且沒有焦點")
    func focusedField_按下完成鍵_金額保留且沒有焦點() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = QuoteStoreFactory.live(environment: environment).make()
            handle.host.focusedField = .itemPrice
            handle.host.send(QuoteViewState.FocusedField.itemPrice.changeIntent(value: 1_000))

            // When
            handle.host.focusedField = nil
            handle.host.send(QuoteViewState.FocusedField.itemPrice.changeIntent(value: 1_200))

            // Then
            #expect(handle.host.viewState.itemPrice == 1_200)
            #expect(handle.host.focusedField == nil)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證開啟幣別選擇器時收起鍵盤，已輸入的金額保留
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("開啟幣別選擇器時收起鍵盤而且金額保留")
    func send_開啟幣別選擇器_收起鍵盤且金額保留() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = QuoteStoreFactory.live(environment: environment).make()
            handle.host.focusedField = .itemPrice
            handle.host.send(QuoteViewState.FocusedField.itemPrice.changeIntent(value: 1_000))

            // When
            handle.host.send(SharedPresentation.quote.QuoteIntent.CurrencyPickerTapped.shared)

            // Then
            #expect(handle.host.viewState.presentedPicker == .currency)
            #expect(handle.host.viewState.itemPrice == 1_000)
            #expect(handle.host.focusedField == nil)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證 Preview 的 handle 顯示固定內容，送出意圖沒有作用
    @Test("Preview 的 handle 顯示固定內容")
    func previewValue_固定資料_送出意圖沒有作用() {
        // Given
        let handle = QuoteStoreFactory.previewValue.make()

        // When
        handle.host.send(SharedPresentation.quote.QuoteIntent.CurrencyPickerTapped.shared)

        // Then
        #expect(handle.host.viewState == QuoteViewState.sample)
        #expect(handle.close().isEmpty)
    }
}
