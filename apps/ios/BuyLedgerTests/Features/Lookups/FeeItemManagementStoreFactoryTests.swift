//
//  FeeItemManagementStoreFactoryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `FeeItemManagementStoreFactory` 的單元測試，涵蓋建立的 handle、輸入時的焦點、關閉表單與 Preview 的固定資料
@MainActor
struct FeeItemManagementStoreFactoryTests {

    /// 驗證正式工廠建立的 handle 一開始還沒讀到主檔也沒有呈現，開啟新增表單後在同一次更新內出現
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("正式工廠建立的 handle 可以開啟新增表單")
    func make_共用資料庫_可以開啟新增表單() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = FeeItemManagementStoreFactory(environment: environment).make()
            let initial = handle.host.viewState

            // When
            handle.host.send(FeeItemManagementIntent.AddButtonTapped.shared)

            // Then
            #expect(initial == .makeSample(hasLoaded: false))
            #expect(handle.host.viewState.form == .makeSample())
            #expect(handle.host.viewState.isPresentingModal)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證連續輸入名稱與數值時宿主立即是新值，焦點留在正在輸入的欄位
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("連續輸入時立即更新而且焦點不動")
    func send_連續輸入名稱與數值_立即更新且焦點不動() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = FeeItemManagementStoreFactory(environment: environment).make()
            handle.host.send(FeeItemManagementIntent.AddButtonTapped.shared)
            handle.host.focusedField = .name

            // When
            handle.host.send(FeeItemManagementIntent.NameChanged(name: "包"))
            handle.host.send(FeeItemManagementIntent.NameChanged(name: "包材費"))
            let focusWhileTypingName = handle.host.focusedField
            handle.host.focusedField = .value
            handle.host.send(FeeItemManagementIntent.ValueChanged(value: "12.5"))

            // Then
            #expect(focusWhileTypingName == .name)
            #expect(handle.host.viewState.form?.name == "包材費")
            #expect(handle.host.viewState.form?.value == .literal("12.5"))
            #expect(handle.host.focusedField == .value)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證切換計算方式與開關時已輸入的內容保留，切成比例後才顯示比例基準
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("切換計算方式後輸入保留，並顯示比例基準")
    func send_切換計算方式_輸入保留並顯示比例基準() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = FeeItemManagementStoreFactory(environment: environment).make()
            handle.host.send(FeeItemManagementIntent.AddButtonTapped.shared)
            handle.host.send(FeeItemManagementIntent.NameChanged(name: "平台手續費"))
            handle.host.send(FeeItemManagementIntent.ValueChanged(value: "5"))

            // When
            handle.host.send(
                FeeItemManagementIntent.CalculationSelected(
                    calculation: FeeCalculation.rate.sharedFeeCalculation
                )
            )
            handle.host.send(
                FeeItemManagementIntent.RateBaseSelected(
                    rateBase: FeeRateBase.foreignCardPayment.sharedFeeRateBase
                )
            )
            handle.host.send(
                FeeItemManagementIntent.RoundingSelected(
                    rounding: FeeRounding.roundDown.sharedFeeRounding
                )
            )
            handle.host.send(FeeItemManagementIntent.AppliesToNewOrdersChanged(isOn: true))

            // Then
            let form = try #require(handle.host.viewState.form)
            #expect(form.name == "平台手續費")
            #expect(form.value == 5)
            #expect(form.calculation == .rate)
            #expect(form.showsRateBase)
            #expect(form.rateBase == .foreignCardPayment)
            #expect(form.rounding == .roundDown)
            #expect(form.appliesToNewOrders)
            #expect(handle.close().isEmpty)
        }
    }

    // spectra-scenario: lookup-management / Invalid values keep the editor open
    /// 驗證名稱空白時表單留著並顯示原因，焦點不動，繼續輸入後原因消失
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("名稱空白時留在表單顯示原因，繼續輸入後消失")
    func send_名稱空白時儲存_留在表單顯示原因() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = FeeItemManagementStoreFactory(environment: environment).make()
            handle.host.send(FeeItemManagementIntent.AddButtonTapped.shared)
            handle.host.focusedField = .name

            // When
            handle.host.send(FeeItemManagementIntent.SaveButtonTapped.shared)
            let rejected = handle.host.viewState.form
            let focusAfterRejection = handle.host.focusedField
            handle.host.send(FeeItemManagementIntent.NameChanged(name: "包材費"))

            // Then
            #expect(rejected?.rejection == .invalidValue(.emptyName))
            #expect(focusAfterRejection == .name)
            #expect(handle.host.viewState.form?.rejection == nil)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證沒有輸入時取消直接關閉表單並收起鍵盤
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("沒有輸入時取消直接關閉表單並收起鍵盤")
    func send_沒有輸入時取消_關閉表單並收起鍵盤() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = FeeItemManagementStoreFactory(environment: environment).make()
            handle.host.send(FeeItemManagementIntent.AddButtonTapped.shared)
            handle.host.focusedField = .name

            // When
            handle.host.send(FeeItemManagementIntent.CancelButtonTapped.shared)

            // Then
            #expect(handle.host.viewState.form == nil)
            #expect(handle.host.focusedField == nil)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證有輸入時取消先詢問，繼續編輯時輸入與焦點都保留，確認捨棄後才關閉
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("有輸入時取消先詢問，繼續編輯時輸入與焦點保留")
    func send_有輸入時取消_先詢問再關閉() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = FeeItemManagementStoreFactory(environment: environment).make()
            handle.host.send(FeeItemManagementIntent.AddButtonTapped.shared)
            handle.host.focusedField = .name
            handle.host.send(FeeItemManagementIntent.NameChanged(name: "包材費"))

            // When
            handle.host.send(FeeItemManagementIntent.CancelButtonTapped.shared)
            let asking = handle.host.viewState.form
            handle.host.send(FeeItemManagementIntent.DiscardCancelled.shared)
            let kept = handle.host.viewState.form
            let focusAfterKeeping = handle.host.focusedField
            handle.host.send(FeeItemManagementIntent.CancelButtonTapped.shared)
            handle.host.send(FeeItemManagementIntent.DiscardConfirmed.shared)

            // Then
            #expect(asking?.isDiscardConfirmationPresented == true)
            #expect(kept?.isDiscardConfirmationPresented == false)
            #expect(kept?.name == "包材費")
            #expect(focusAfterKeeping == .name)
            #expect(handle.host.viewState.form == nil)
            #expect(handle.host.focusedField == nil)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證 Preview 的 handle 顯示固定內容，送出意圖沒有作用
    @Test("Preview 的 handle 顯示固定內容")
    func previewValue_固定資料_送出意圖沒有作用() {
        // Given
        let handle = FeeItemManagementStoreFactory.previewValue.make()

        // When
        handle.host.send(FeeItemManagementIntent.AddButtonTapped.shared)

        // Then
        #expect(handle.host.viewState == FeeItemManagementViewState.sample)
        #expect(handle.close().isEmpty)
    }
}

// MARK: - Nested Types

private extension FeeItemManagementStoreFactoryTests {

    /// 送給共用 Store 的意圖
    typealias FeeItemManagementIntent
        = SharedPresentation.lookups.feeitems.FeeItemManagementIntent
}
