//
//  QuoteFeaturePickersTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/16.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `QuoteFeature` 選擇器的單元測試，涵蓋付款方式的可選條件、三個選擇器的選項，以及四個選擇器的開啟、互斥與關閉
struct QuoteFeaturePickersTests {

    // MARK: - Properties

    /// 測試用的主檔目錄：官網接受三種付款方式，面交與蝦皮沒有接受任何付款方式，另有三個費用項目
    private let catalog = LookupCatalog(
        orderSourceInfos: [
            .fixture(
                name: "官網",
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(paymentMethodName: "Visa", fees: []),
                    AcceptedPaymentMethod(paymentMethodName: "Apple Pay", fees: []),
                    AcceptedPaymentMethod(paymentMethodName: "LINE Pay", fees: []),
                ]
            ),
            .fixture(name: "面交"),
            .fixture(name: "蝦皮"),
        ],
        feeItems: [
            .fixture(name: "金流手續費"),
            .fixture(name: "包材費", calculation: .fixedAmount),
            .fixture(name: "平台手續費"),
        ]
    )

    // spectra-scenario: quote-pricing-formula / The payment method waits for the order source
    /// 驗證尚未選訂單來源時，付款方式不可選擇，畫面的付款方式列因此無法點選
    @Test
    func isPaymentMethodSelectable_尚未選訂單來源_不可選擇() {
        // Given
        let state = QuoteFeature.State(feeEntries: [])

        // When
        let isSelectable = state.isPaymentMethodSelectable

        // Then
        #expect(isSelectable == false)
    }

    /// 驗證已選訂單來源後，付款方式可以選擇
    @Test
    func isPaymentMethodSelectable_已選訂單來源_可選擇() {
        // Given
        let state = QuoteFeature.State(orderSource: "官網", feeEntries: [])

        // When
        let isSelectable = state.isPaymentMethodSelectable

        // Then
        #expect(isSelectable)
    }

    /// 驗證訂單來源選項列出主檔的全部訂單來源，順序與主檔相同
    @Test
    @MainActor
    func orderSourceOptions_主檔有三個訂單來源_列出全部來源名稱() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            @Shared(.lookupCatalog) var sharedCatalog: LookupCatalog
            $sharedCatalog.withLock {
                $0 = catalog
            }
            let state = QuoteFeature.State(feeEntries: [])

            // When
            let options = state.orderSourceOptions

            // Then
            #expect(options == ["官網", "面交", "蝦皮"])
        }
    }

    /// 驗證付款方式選項只列出目前訂單來源接受的付款方式，並依名稱排序，不依主檔的設定順序
    @Test
    @MainActor
    func paymentMethodOptions_訂單來源接受三種付款方式_只列接受的並依名稱排序() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            @Shared(.lookupCatalog) var sharedCatalog: LookupCatalog
            $sharedCatalog.withLock {
                $0 = catalog
            }
            let state = QuoteFeature.State(orderSource: "官網", feeEntries: [])

            // When
            let options = state.paymentMethodOptions

            // Then
            #expect(options == ["Apple Pay", "LINE Pay", "Visa"])
        }
    }

    /// 驗證訂單來源沒有設定接受的付款方式時，付款方式選項為空，不退回列出主檔的全部付款方式
    @Test
    @MainActor
    func paymentMethodOptions_訂單來源沒有接受付款方式_沒有選項() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            @Shared(.lookupCatalog) var sharedCatalog: LookupCatalog
            $sharedCatalog.withLock {
                $0 = catalog
            }
            let state = QuoteFeature.State(orderSource: "面交", feeEntries: [])

            // When
            let options = state.paymentMethodOptions

            // Then
            #expect(options == [])
        }
    }

    /// 驗證尚未選訂單來源時，付款方式選項為空
    @Test
    @MainActor
    func paymentMethodOptions_尚未選訂單來源_沒有選項() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            @Shared(.lookupCatalog) var sharedCatalog: LookupCatalog
            $sharedCatalog.withLock {
                $0 = catalog
            }
            let state = QuoteFeature.State(feeEntries: [])

            // When
            let options = state.paymentMethodOptions

            // Then
            #expect(options == [])
        }
    }

    /// 驗證可加入的費用項目只列主檔中尚未在費用清單的項目，並依名稱排序
    @Test
    @MainActor
    func addableFeeItemNames_部分費用已在清單_只列尚未加入的並依名稱排序() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            @Shared(.lookupCatalog) var sharedCatalog: LookupCatalog
            $sharedCatalog.withLock {
                $0 = catalog
            }
            let state = QuoteFeature.State(feeEntries: [.fixture(name: "平台手續費")])

            // When
            let names = state.addableFeeItemNames

            // Then
            #expect(names == ["包材費", "金流手續費"])
        }
    }

    /// 驗證點選訂單來源列時開啟訂單來源選擇器，並收起數字鍵盤，避免鍵盤蓋住選擇器
    @Test
    @MainActor
    func orderSourcePickerTapped_持有鍵盤焦點_開啟選擇器並收起鍵盤() async {
        // Given
        let store = TestStore(
            initialState: QuoteFeature.State(feeEntries: [], focusedField: .itemPrice)
        ) {
            QuoteFeature()
        }

        // When
        await store.send(.view(.orderSourcePickerTapped)) {
            $0.focusedField = nil
            $0.destination = .orderSourcePicker
        }

        // Then
        #expect(store.state.destination == .orderSourcePicker)
    }

    // spectra-scenario: quote-pricing-formula / The payment method waits for the order source
    /// 驗證尚未選訂單來源時點選付款方式列，不會開啟選擇器，也不改變鍵盤焦點
    @Test
    @MainActor
    func paymentMethodPickerTapped_尚未選訂單來源_不開啟選擇器() async {
        // Given
        let store = TestStore(
            initialState: QuoteFeature.State(feeEntries: [], focusedField: .itemPrice)
        ) {
            QuoteFeature()
        }

        // When
        await store.send(.view(.paymentMethodPickerTapped))

        // Then
        #expect(store.state.destination == nil)
        #expect(store.state.focusedField == .itemPrice)
    }

    /// 驗證已選訂單來源時點選付款方式列，開啟付款方式選擇器並收起數字鍵盤
    @Test
    @MainActor
    func paymentMethodPickerTapped_已選訂單來源_開啟選擇器並收起鍵盤() async {
        // Given
        let store = TestStore(
            initialState: QuoteFeature.State(
                orderSource: "官網",
                feeEntries: [],
                focusedField: .targetMarginPercent
            )
        ) {
            QuoteFeature()
        }

        // When
        await store.send(.view(.paymentMethodPickerTapped)) {
            $0.focusedField = nil
            $0.destination = .paymentMethodPicker
        }

        // Then
        #expect(store.state.destination == .paymentMethodPicker)
    }

    /// 驗證點選加入費用時開啟費用項目選擇器，並收起數字鍵盤
    @Test
    @MainActor
    func feeItemPickerTapped_持有鍵盤焦點_開啟選擇器並收起鍵盤() async {
        // Given
        let store = TestStore(
            initialState: QuoteFeature.State(feeEntries: [], focusedField: .feeValue(name: "平台手續費"))
        ) {
            QuoteFeature()
        }

        // When
        await store.send(.view(.feeItemPickerTapped)) {
            $0.focusedField = nil
            $0.destination = .feeItemPicker
        }

        // Then
        #expect(store.state.destination == .feeItemPicker)
    }

    /// 驗證幣別選擇器呈現中點選訂單來源列，不開啟訂單來源選擇器，鍵盤焦點也維持原樣，避免兩個選擇器同時呈現
    @Test
    @MainActor
    func orderSourcePickerTapped_幣別選擇器呈現中_不開啟訂單來源選擇器() async {
        // Given
        var initialState = QuoteFeature.State(feeEntries: [], focusedField: .itemPrice)
        initialState.destination = .currencyPicker
        let store = TestStore(initialState: initialState) {
            QuoteFeature()
        }

        // When
        await store.send(.view(.orderSourcePickerTapped))

        // Then
        #expect(store.state.destination == .currencyPicker)
        #expect(store.state.focusedField == .itemPrice)
    }

    /// 驗證付款方式選擇器呈現中點選訂單來源列，不開啟訂單來源選擇器，鍵盤焦點也維持原樣，避免單一呈現狀態被換掉
    @Test
    @MainActor
    func orderSourcePickerTapped_付款方式選擇器呈現中_不開啟訂單來源選擇器() async {
        // Given
        var initialState = QuoteFeature.State(
            orderSource: "官網",
            feeEntries: [],
            focusedField: .itemPrice
        )
        initialState.destination = .paymentMethodPicker
        let store = TestStore(initialState: initialState) {
            QuoteFeature()
        }

        // When
        await store.send(.view(.orderSourcePickerTapped))

        // Then
        #expect(store.state.destination == .paymentMethodPicker)
        #expect(store.state.focusedField == .itemPrice)
    }

    /// 驗證幣別選擇器呈現中點選付款方式列，不開啟付款方式選擇器，鍵盤焦點也維持原樣
    @Test
    @MainActor
    func paymentMethodPickerTapped_幣別選擇器呈現中_不開啟付款方式選擇器() async {
        // Given
        var initialState = QuoteFeature.State(
            orderSource: "官網",
            feeEntries: [],
            focusedField: .itemPrice
        )
        initialState.destination = .currencyPicker
        let store = TestStore(initialState: initialState) {
            QuoteFeature()
        }

        // When
        await store.send(.view(.paymentMethodPickerTapped))

        // Then
        #expect(store.state.destination == .currencyPicker)
        #expect(store.state.focusedField == .itemPrice)
    }

    /// 驗證幣別選擇器呈現中點選加入費用，不開啟費用項目選擇器，鍵盤焦點也維持原樣
    @Test
    @MainActor
    func feeItemPickerTapped_幣別選擇器呈現中_不開啟費用項目選擇器() async {
        // Given
        var initialState = QuoteFeature.State(feeEntries: [], focusedField: .itemPrice)
        initialState.destination = .currencyPicker
        let store = TestStore(initialState: initialState) {
            QuoteFeature()
        }

        // When
        await store.send(.view(.feeItemPickerTapped))

        // Then
        #expect(store.state.destination == .currencyPicker)
        #expect(store.state.focusedField == .itemPrice)
    }

    /// 驗證訂單來源選擇器呈現中點選來源幣別按鈕，不開啟幣別選擇器，鍵盤焦點也維持原樣，避免兩個選擇器同時呈現
    @Test
    @MainActor
    func currencyPickerTapped_訂單來源選擇器呈現中_不開啟幣別選擇器() async {
        // Given
        var initialState = QuoteFeature.State(feeEntries: [], focusedField: .itemPrice)
        initialState.destination = .orderSourcePicker
        let store = TestStore(initialState: initialState) {
            QuoteFeature()
        }

        // When
        await store.send(.view(.currencyPickerTapped))

        // Then
        #expect(store.state.destination == .orderSourcePicker)
        #expect(store.state.focusedField == .itemPrice)
    }

    /// 驗證付款方式選擇器呈現中點選來源幣別按鈕，不開啟幣別選擇器，鍵盤焦點也維持原樣
    @Test
    @MainActor
    func currencyPickerTapped_付款方式選擇器呈現中_不開啟幣別選擇器() async {
        // Given
        var initialState = QuoteFeature.State(
            orderSource: "官網",
            feeEntries: [],
            focusedField: .itemPrice
        )
        initialState.destination = .paymentMethodPicker
        let store = TestStore(initialState: initialState) {
            QuoteFeature()
        }

        // When
        await store.send(.view(.currencyPickerTapped))

        // Then
        #expect(store.state.destination == .paymentMethodPicker)
        #expect(store.state.focusedField == .itemPrice)
    }

    /// 驗證費用項目選擇器呈現中點選來源幣別按鈕，不開啟幣別選擇器，鍵盤焦點也維持原樣
    @Test
    @MainActor
    func currencyPickerTapped_費用項目選擇器呈現中_不開啟幣別選擇器() async {
        // Given
        var initialState = QuoteFeature.State(feeEntries: [], focusedField: .itemPrice)
        initialState.destination = .feeItemPicker
        let store = TestStore(initialState: initialState) {
            QuoteFeature()
        }

        // When
        await store.send(.view(.currencyPickerTapped))

        // Then
        #expect(store.state.destination == .feeItemPicker)
        #expect(store.state.focusedField == .itemPrice)
    }

    /// 驗證訂單來源選擇器開啟中選定來源時，來源寫入狀態並關閉選擇器
    @Test
    @MainActor
    func orderSourceSelected_選擇器開啟中_寫入來源並關閉選擇器() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            @Shared(.lookupCatalog) var sharedCatalog: LookupCatalog
            $sharedCatalog.withLock {
                $0 = catalog
            }
            var initialState = QuoteFeature.State(feeEntries: [])
            initialState.destination = .orderSourcePicker
            let store = TestStore(initialState: initialState) {
                QuoteFeature()
            }

            // When
            await store.send(.view(.orderSourceSelected("蝦皮"))) {
                $0.orderSource = "蝦皮"
                $0.destination = nil
            }

            // Then
            #expect(store.state.orderSource == "蝦皮")
        }
    }

    /// 驗證付款方式選擇器開啟中選定付款方式時，付款方式寫入狀態並關閉選擇器
    @Test
    @MainActor
    func paymentMethodSelected_選擇器開啟中_寫入付款方式並關閉選擇器() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            @Shared(.lookupCatalog) var sharedCatalog: LookupCatalog
            $sharedCatalog.withLock {
                $0 = catalog
            }
            var initialState = QuoteFeature.State(orderSource: "官網", feeEntries: [])
            initialState.destination = .paymentMethodPicker
            let store = TestStore(initialState: initialState) {
                QuoteFeature()
            }

            // When
            await store.send(.view(.paymentMethodSelected("Visa"))) {
                $0.paymentMethod = "Visa"
                $0.destination = nil
            }

            // Then
            #expect(store.state.paymentMethod == "Visa")
        }
    }

    /// 驗證費用項目選擇器開啟中選定項目時，項目以預設值加入費用清單並關閉選擇器
    @Test
    @MainActor
    func feeItemSelected_選擇器開啟中_加入費用並關閉選擇器() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            @Shared(.lookupCatalog) var sharedCatalog: LookupCatalog
            $sharedCatalog.withLock {
                $0 = catalog
            }
            var initialState = QuoteFeature.State(feeEntries: [])
            initialState.destination = .feeItemPicker
            let store = TestStore(initialState: initialState) {
                QuoteFeature()
            }

            // When
            await store.send(.view(.feeItemSelected("包材費"))) {
                $0.feeEntries = [.fixture(name: "包材費", calculation: .fixedAmount)]
                $0.destination = nil
            }

            // Then
            #expect(store.state.feeEntries.map(\.name) == ["包材費"])
        }
    }

    /// 驗證使用者下滑關閉選擇器時，呈現狀態被清除，已選的訂單來源與費用都不受影響
    @Test
    @MainActor
    func destination_使用者下滑關閉選擇器_清除呈現狀態並保留選取() async {
        // Given
        var initialState = QuoteFeature.State(orderSource: "官網", feeEntries: [])
        initialState.destination = .paymentMethodPicker
        let store = TestStore(initialState: initialState) {
            QuoteFeature()
        }

        // When
        await store.send(.destination(.dismiss)) {
            $0.destination = nil
        }

        // Then
        #expect(store.state.orderSource == "官網")
    }

    /// 驗證使用者下滑關閉幣別選擇器時，呈現狀態被清除，來源幣別維持原樣
    @Test
    @MainActor
    func destination_使用者下滑關閉幣別選擇器_清除呈現狀態並保留來源幣別() async {
        // Given
        var initialState = QuoteFeature.State(feeEntries: [])
        initialState.destination = .currencyPicker
        let store = TestStore(initialState: initialState) {
            QuoteFeature()
        }

        // When
        await store.send(.destination(.dismiss)) {
            $0.destination = nil
        }

        // Then
        #expect(store.state.rateSource.fromCurrency == .krw)
    }
}
