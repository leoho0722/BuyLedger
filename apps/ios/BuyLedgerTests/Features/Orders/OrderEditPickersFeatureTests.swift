//
//  OrderEditPickersFeatureTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/8.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrderEditPickersFeature` 與 `OrderEditFeature` 的單元測試，涵蓋新增選項請求與完成前的清單、草稿維持原值，以及費用項目的選擇與補齊選項時的欄位傳遞
@MainActor
@Suite(.dependencies(TestEnvironment.fixDateEnvironment))
struct OrderEditPickersFeatureTests {

    /// 驗證分類輸入的首尾空白與換行去除後送出新增請求，清單維持原值
    @Test
    func addCategoryTapped_子層新增選項_保留清單並送出寫入請求() async {
        // Given
        let draft = OrderDraft(original: nil, currentDate: TestEnvironment.fixedNow)
        let initial = OrderEditPickersFeature.State(
            options: OrderEditOptions(categories: ["A"], calendar: TestEnvironment.fixedCalendar()),
            draft: draft
        )
        let store = TestStore(initialState: initial) {
            OrderEditPickersFeature()
        }

        // When
        await store.send(.view(.addCategoryTapped(" B \n")))

        // Then
        await store.receive(
            \.delegate,
            .addOptionRequested(kind: .category, name: "B", flags: .none)
        )
        #expect(store.state.options.categories == ["A"])
    }

    /// 驗證補齊草稿使用值後，費用項目與訂單來源設定原樣保留，不因重建選項清單而被丟掉
    @Test
    func init_補齊選項_保留費用項目與訂單來源設定() {
        // Given
        let feeItems = [FeeItemInfo.fixture(name: "刷卡手續費")]
        let orderSourceInfos = [OrderSourceInfo.fixture(name: "蝦皮")]
        let draft = OrderDraft(original: nil, currentDate: TestEnvironment.fixedNow)
        let options = OrderEditOptions(
            feeItems: feeItems,
            orderSourceInfos: orderSourceInfos,
            calendar: TestEnvironment.fixedCalendar()
        )

        // When
        let state = OrderEditPickersFeature.State(options: options, draft: draft)

        // Then
        #expect(state.options.feeItems == feeItems)
        #expect(state.options.orderSourceInfos == orderSourceInfos)
    }

    /// 驗證以主檔目錄替換由主檔衍生的選項時，付款方式與旗標、訂單來源設定與費用項目整份改用主檔目錄，其餘選項維持原值
    @Test
    func replaceCatalogDerivedOptions_主檔目錄有新設定_整份替換並保留其他選項() {
        // Given
        let draft = OrderDraft(original: nil, currentDate: TestEnvironment.fixedNow)
        var state = OrderEditPickersFeature.State(
            options: OrderEditOptions(
                categories: ["美妝"],
                paymentMethods: [PaymentMethodInfo(name: "現金", flags: .none)],
                feeItems: [FeeItemInfo.fixture(name: "刷卡手續費")],
                orderSourceInfos: [OrderSourceInfo.fixture(name: "舊來源")],
                calendar: TestEnvironment.fixedCalendar()
            ),
            draft: draft
        )
        let catalog = LookupCatalog(
            orderSourceInfos: [OrderSourceInfo.fixture(name: "蝦皮")],
            categories: ["服飾"],
            paymentMethods: [PaymentMethodInfo(name: "信用卡", flags: .none)],
            feeItems: [FeeItemInfo.fixture(name: "包材費")]
        )

        // When
        state.replaceCatalogDerivedOptions(from: catalog, draft: draft)

        // Then
        #expect(state.options.paymentMethods == catalog.paymentMethods)
        #expect(state.options.orderSourceInfos == catalog.orderSourceInfos)
        #expect(state.options.feeItems == catalog.feeItems)
        #expect(state.options.categories == ["美妝"])
    }

    /// 驗證草稿使用的付款方式不在主檔目錄時，替換後仍補入該付款方式且沒有任何旗標
    @Test
    func replaceCatalogDerivedOptions_草稿的付款方式不在主檔_補入沒有旗標的付款方式() {
        // Given
        var draft = OrderDraft(original: nil, currentDate: TestEnvironment.fixedNow)
        draft.paymentMethod = "Zelle"
        var state = OrderEditPickersFeature.State(draft: draft)
        let catalog = LookupCatalog(paymentMethods: [PaymentMethodInfo(name: "Visa", flags: .none)])

        // When
        state.replaceCatalogDerivedOptions(from: catalog, draft: draft)

        // Then
        #expect(
            state.options.paymentMethods == [
                PaymentMethodInfo(name: "Visa", flags: .none),
                PaymentMethodInfo(name: "Zelle", flags: .none),
            ]
        )
    }

    /// 驗證點擊其他成本區的新增費用時，推入費用項目選擇器
    @Test
    func feeItemPickerTapped_點擊新增費用_開啟費用項目選擇器() async {
        // Given
        let draft = OrderDraft(original: nil, currentDate: TestEnvironment.fixedNow)
        let initial = OrderEditPickersFeature.State(draft: draft)
        let store = TestStore(initialState: initial) {
            OrderEditPickersFeature()
        }

        // When
        await store.send(.view(.feeItemPickerTapped)) {
            $0.pickerRoute = .feeItem
        }

        // Then
        #expect(store.state.pickerRoute == .feeItem)
    }

    /// 驗證在費用項目選擇器選定項目後，選取結果交給父層加入草稿，選項清單維持原值
    @Test
    func feeItemSelected_選定費用項目_轉交父層加入() async {
        // Given
        let draft = OrderDraft(original: nil, currentDate: TestEnvironment.fixedNow)
        let options = OrderEditOptions(
            feeItems: [FeeItemInfo.fixture(name: "包材費")],
            calendar: TestEnvironment.fixedCalendar()
        )
        let initial = OrderEditPickersFeature.State(options: options, draft: draft)
        let store = TestStore(initialState: initial) {
            OrderEditPickersFeature()
        }

        // When
        await store.send(.view(.feeItemSelected("包材費")))

        // Then
        await store.receive(\.delegate, .feeItemSelected("包材費"))
        #expect(store.state.options.feeItems == [FeeItemInfo.fixture(name: "包材費")])
    }

    /// 驗證選項選擇器送來新增分類的請求時，編輯表單保留清單與草稿，只把請求原樣送出
    @Test
    func pickers_子層新增分類_保留清單草稿並轉送主檔請求() async {
        // Given
        var initial = OrderEditFeature.State(
            id: UUID(0),
            options: OrderEditOptions(categories: ["A"], calendar: TestEnvironment.fixedCalendar()),
            currentDate: TestEnvironment.fixedNow
        )
        initial.draft.categories = ["A"]
        let store = TestStore(initialState: initial) {
            OrderEditFeature()
        }

        // When
        await store.send(.pickers(.view(.addCategoryTapped("B"))))

        // Then
        await store.receive(
            \.pickers.delegate,
            .addOptionRequested(kind: .category, name: "B", flags: .none)
        )
        await store.receive(
            \.delegate,
            .addOptionRequested(kind: .category, name: "B", flags: .none)
        )
        #expect(store.state.pickers.options.categories == ["A"])
        #expect(store.state.draft.categories == ["A"])
    }
}
