//
//  SnapshotToolsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/5.
//

import ComposableArchitecture
import SnapshotTesting
import SwiftUI
import Testing

@testable import BuyLedger

/// `QuoteView` 與 `FxView` 的快照測試，涵蓋試算報價與匯率工具畫面
@MainActor
@Suite(.dependencies(TestEnvironment.fixDateEnvironment))
struct SnapshotToolsTests {

    /// 驗證報價試算填入非零的商品價格與目標毛利時，建議售價卡片與成本拆解都顯示實際數字，不是破折號，畫面符合基準圖
    @Test
    func quoteView_非零試算輸入_顯示成本與建議售價() {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(
                fromCurrency: .krw,
                snapshot: FxRateSnapshot.fallback
            ),
            itemPrice: 100_000,
            foreignDomesticShipping: 5_000,
            internationalShippingTWD: 180,
            targetMarginPercent: 25
        )

        let store = Store(initialState: state) {
            QuoteFeature()
        } withDependencies: {
            $0.currencyMetadataService.fetchCodes = {
                []
            }
        }

        // When
        let view = QuoteView(store: store)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證報價試算在最大輔助字級時輸入列改為堆疊排列，畫面符合基準圖
    @Test
    func quoteView_最大輔助字級_輸入列堆疊排列() {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(
                fromCurrency: .krw,
                snapshot: FxRateSnapshot.fallback
            ),
            itemPrice: 100_000,
            foreignDomesticShipping: 5_000,
            internationalShippingTWD: 180,
            targetMarginPercent: 25
        )

        let store = Store(initialState: state) {
            QuoteFeature()
        } withDependencies: {
            $0.currencyMetadataService.fetchCodes = {
                []
            }
        }

        // When
        let view = QuoteView(store: store)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.dynamicTypeSize, .accessibility5)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證匯率資料裡沒有所選幣別 (韓圓) 的匯率時，報價頁顯示錯誤狀態，畫面符合基準圖
    @Test
    func quoteView_沒有可用匯率_顯示錯誤狀態() {
        // Given
        let unavailableSnapshot = FxRateSnapshot(
            date: Date(timeIntervalSince1970: 0),
            base: .twd,
            rates: [.twd: 1]
        )
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .krw, snapshot: unavailableSnapshot)
        )

        let store = Store(initialState: state) {
            QuoteFeature()
        } withDependencies: {
            $0.currencyMetadataService.fetchCodes = {
                []
            }
        }

        // When
        let view = QuoteView(store: store)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證報價試算選了訂單來源與付款方式並帶入兩筆費用時，費用卡列出選擇列與費用列，成本拆解逐項列出國內運費與費用，畫面符合基準圖
    @Test
    func quoteView_含訂單來源付款方式與兩筆費用_顯示費用卡與逐項拆解() {
        // Given
        let state = makeFeeEntriesState()

        let store = Store(initialState: state) {
            QuoteFeature()
        } withDependencies: {
            $0.currencyMetadataService.fetchCodes = {
                []
            }
        }

        // When
        let view = QuoteView(store: store)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 1800)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證報價試算在輔助字級 3 時，費用列與選擇列改為上下堆疊排列，畫面符合基準圖
    @Test
    func quoteView_輔助字級三含費用_費用列與選擇列堆疊排列() {
        // Given
        let state = makeFeeEntriesState()

        let store = Store(initialState: state) {
            QuoteFeature()
        } withDependencies: {
            $0.currencyMetadataService.fetchCodes = {
                []
            }
        }

        // When
        let view = QuoteView(store: store)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.dynamicTypeSize, .accessibility3)
            .frame(width: 393, height: 3600)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證報價試算的可用比例用盡時，成本拆解卡改顯示無法拆解的說明，不列任何金額，畫面符合基準圖
    @Test
    func quoteView_可用比例用盡_成本拆解卡顯示說明() {
        // Given
        let state = QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .twd),
            itemPrice: 1_000,
            targetMarginPercent: 98,
            feeEntries: [
                .fixture(name: "金流手續費", value: Decimal.literal("0.0275"), origin: .paymentMethod),
            ]
        )

        let store = Store(initialState: state) {
            QuoteFeature()
        } withDependencies: {
            $0.currencyMetadataService.fetchCodes = {
                []
            }
        }

        // When
        let view = QuoteView(store: store)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 1800)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證匯率工具已有匯率資料時顯示已連線狀態，畫面符合基準圖
    @Test
    func fxView_已載入匯率快照_顯示連線狀態() {
        // Given
        let state = FxFeature.State(snapshot: FxRateSnapshot.fallback)
        let store = Store<FxFeature.State, FxFeature.Action>(initialState: state) {
            EmptyReducer()
        }

        // When
        let view = FxView(store: store)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證匯率工具載入失敗時顯示錯誤橫幅與重試鍵，畫面符合基準圖
    @Test
    func fxView_匯率載入失敗_顯示錯誤橫幅與重試鍵() {
        // Given
        let state = FxFeature.State(errorMessage: "fx.rates.message.networkErrorOccurred")
        let store = Store<FxFeature.State, FxFeature.Action>(initialState: state) {
            EmptyReducer()
        }

        // When
        let view = FxView(store: store)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image)
    }
}

// MARK: - Private Method

private extension SnapshotToolsTests {

    /// 建立選了訂單來源與付款方式、帶入包材費與 2.75% 金流手續費的報價狀態
    ///
    /// - Returns: 含國內運費、國際運費、30% 目標毛利與兩筆費用的報價狀態
    func makeFeeEntriesState() -> QuoteFeature.State {
        QuoteFeature.State(
            rateSource: QuoteRateFeature.State(fromCurrency: .twd),
            itemPrice: 1_000,
            domesticShippingTWD: 60,
            internationalShippingTWD: 100,
            targetMarginPercent: 30,
            orderSource: "蝦皮",
            paymentMethod: "信用卡",
            feeEntries: [
                .fixture(name: "包材費", calculation: .fixedAmount, value: 30),
                .fixture(name: "金流手續費", value: Decimal.literal("0.0275"), origin: .paymentMethod),
            ]
        )
    }
}
