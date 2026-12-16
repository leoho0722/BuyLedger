//
//  OrderEditFeatureFeeRatePercentTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/7.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrderEditFeature` 的費用比例百分比換算測試，以 `TestStore` 送出畫面實際送出的費用數值事件
@MainActor
struct OrderEditFeatureFeeRatePercentTests {

    // spectra-scenario: order-editor-options / A two-decimal percentage is stored exactly
    // spectra-scenario: order-editor-options / A two-decimal percentage is stored exactly / percentage entry
    /// 驗證在比例費用輸入規格範例的百分比時，先四捨五入到小數點後兩位再除以一百寫回費用數值，讀回的百分比符合規格，且草稿標為已修改
    ///
    /// - Parameter example: 規格範例與獨立的期望字面值
    @Test(arguments: ConversionExample.examples)
    func feeValueChanged_範例百分比_捨入兩位小數後寫回費用數值(example: ConversionExample) async {
        // Given
        let entered = example.entered
        let expectedRate = example.stored
        let expectedPercentage = example.displayed
        let entry = OrderFeeEntry.fixture(name: "刷卡手續費", value: Decimal.literal("0.02"))
        let initial = OrderEditFeature.State(
            original: LedgerOrder.fixture(feeEntries: [entry]),
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )
        let expectedEntry = OrderFeeEntry.fixture(name: "刷卡手續費", value: expectedRate)
        let store = TestStore(initialState: initial) {
            OrderEditFeature()
        }

        // When
        await store.send(.view(.feeValueChanged(name: "刷卡手續費", value: entered))) {
            $0.draft.feeEntries = [expectedEntry]
        }

        // Then
        #expect(store.state.draft.feeEntries.first?.ratePercentage == expectedPercentage)
        #expect(store.state.isDirty)
    }

    /// 驗證負數百分比的中點 (如 -4.565) 向遠離零的方向捨入成 -0.0457，範圍夾限仍由存檔流程處理
    @Test
    func feeValueChanged_負百分比中點_捨入方向遠離零() async {
        // Given
        let entered = Decimal.literal("-4.565")
        let entry = OrderFeeEntry.fixture(name: "刷卡手續費", value: Decimal.literal("0.02"))
        let initial = OrderEditFeature.State(
            original: LedgerOrder.fixture(feeEntries: [entry]),
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )
        let expectedEntry = OrderFeeEntry.fixture(name: "刷卡手續費", value: Decimal.literal("-0.0457"))
        let store = TestStore(initialState: initial) {
            OrderEditFeature()
        }

        // When
        await store.send(.view(.feeValueChanged(name: "刷卡手續費", value: entered))) {
            $0.draft.feeEntries = [expectedEntry]
        }

        // Then
        #expect(store.state.draft.feeEntries.first?.value == Decimal.literal("-0.0457"))
    }

    /// 驗證固定金額費用輸入金額時原樣寫回數值，不套用百分比換算，兩位小數的金額也保留
    @Test
    func feeValueChanged_固定金額_原樣寫回數值() async {
        // Given
        let entry = OrderFeeEntry.fixture(name: "包材費", calculation: .fixedAmount, value: 30)
        let initial = OrderEditFeature.State(
            original: LedgerOrder.fixture(feeEntries: [entry]),
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )
        let expectedEntry = OrderFeeEntry.fixture(
            name: "包材費",
            calculation: .fixedAmount,
            value: Decimal.literal("45.5")
        )
        let store = TestStore(initialState: initial) {
            OrderEditFeature()
        }

        // When
        await store.send(.view(.feeValueChanged(name: "包材費", value: Decimal.literal("45.5")))) {
            $0.draft.feeEntries = [expectedEntry]
        }

        // Then
        #expect(store.state.isDirty)
    }

    // spectra-scenario: order-editor-options / Viewing a rate field without editing it leaves the draft unchanged
    /// 驗證費用數值欄有焦點、沒有輸入就移出時，草稿與初始草稿相同，編輯器不標為已修改
    @Test
    func binding_只聚焦費用數值欄不輸入_草稿不變且未修改() async {
        // Given
        let entry = OrderFeeEntry.fixture(
            name: "平台手續費",
            value: Decimal.literal("0.0456"),
            origin: .orderSource
        )
        var initial = OrderEditFeature.State(
            original: LedgerOrder.fixture(feeEntries: [entry]),
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )
        initial.focusedField = .feeValue(name: "平台手續費")
        let store = TestStore(initialState: initial) {
            OrderEditFeature()
        }

        // When
        await store.send(\.binding.focusedField, nil) {
            $0.focusedField = nil
        }

        // Then
        #expect(store.state.draft == initial.draft)
        #expect(store.state.isDirty == false)
    }

    /// 驗證費用欄讀出顯示的百分比 (4.56) 再原樣寫回時，費用數值不變，草稿不標為已修改
    ///
    /// - Note: 同值寫回不改動草稿，`TestStore` 不帶閉包即斷言狀態不變
    @Test
    func feeValueChanged_寫回目前顯示的百分比_草稿不變且未修改() async {
        // Given
        let entry = OrderFeeEntry.fixture(name: "刷卡手續費", value: Decimal.literal("0.0456"))
        let initial = OrderEditFeature.State(
            original: LedgerOrder.fixture(feeEntries: [entry]),
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )
        let displayed = initial.draft.feeEntries[0].ratePercentage
        let store = TestStore(initialState: initial) {
            OrderEditFeature()
        }

        // When
        await store.send(.view(.feeValueChanged(name: "刷卡手續費", value: displayed)))

        // Then
        #expect(displayed == Decimal.literal("4.56"))
        #expect(store.state.isDirty == false)
    }
}

// MARK: - Nested Types

extension OrderEditFeatureFeeRatePercentTests {

    /// 單列規格範例，預期值由十進位字面值建立
    struct ConversionExample: Sendable {

        /// 規格範例的輸入百分比、儲存費率與再次顯示的百分比
        static let examples: [ConversionExample] = [
            ConversionExample(
                entered: Decimal.literal("4.56"),
                stored: Decimal.literal("0.0456"),
                displayed: Decimal.literal("4.56")
            ),
            ConversionExample(
                entered: Decimal.literal("1.5"),
                stored: Decimal.literal("0.015"),
                displayed: Decimal.literal("1.5")
            ),
            ConversionExample(
                entered: Decimal.literal("2.8"),
                stored: Decimal.literal("0.028"),
                displayed: Decimal.literal("2.8")
            ),
            ConversionExample(
                entered: Decimal.literal("4.567"),
                stored: Decimal.literal("0.0457"),
                displayed: Decimal.literal("4.57")
            ),
            ConversionExample(
                entered: Decimal.literal("4.565"),
                stored: Decimal.literal("0.0457"),
                displayed: Decimal.literal("4.57")
            ),
        ]

        /// 使用者輸入的百分比
        let entered: Decimal

        /// 規格要求儲存的比例值
        let stored: Decimal

        /// 規格要求再次顯示的百分比
        let displayed: Decimal
    }
}
