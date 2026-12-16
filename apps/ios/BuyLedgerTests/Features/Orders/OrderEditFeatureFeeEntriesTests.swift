//
//  OrderEditFeatureFeeEntriesTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/16.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrderEditFeature` 的費用清單測試，涵蓋兩區分組、百分比輸入說明的顯示條件、新訂單帶入、其他成本的加入與刪除，以及草稿是否標為已修改
@MainActor
struct OrderEditFeatureFeeEntriesTests {

    // spectra-scenario: order-editor-options / Entries appear in the section of their origin
    /// 驗證訂單同時有訂單來源、付款方式與其他來源的費用時，手續費區只列前兩種，其他成本區列其他來源的費用
    @Test
    func feeSectionEntries_各來源費用混合_依來源分到兩區() {
        // Given
        let original = LedgerOrder.fixture(feeEntries: [
            OrderFeeEntry.fixture(name: "平台手續費", origin: .orderSource),
            OrderFeeEntry.fixture(name: "金流手續費", origin: .paymentMethod),
            OrderFeeEntry.fixture(name: "刷卡手續費"),
            OrderFeeEntry.fixture(name: "包材費", calculation: .fixedAmount),
        ])
        let state = OrderEditFeature.State(
            original: original,
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )

        // When
        let feeSectionNames = state.feeSectionEntries.map(\.name)
        let otherCostNames = state.otherCostEntries.map(\.name)

        // Then
        #expect(feeSectionNames == ["平台手續費", "金流手續費"])
        #expect(otherCostNames == ["刷卡手續費", "包材費"])
    }

    /// 驗證手續費區同時有固定金額與比例費用時，只要有一筆比例費用就顯示百分比輸入說明
    @Test
    func shouldShowFeeSectionRateNotice_手續費區有比例費用_顯示說明() {
        // Given
        let original = LedgerOrder.fixture(feeEntries: [
            OrderFeeEntry.fixture(name: "平台手續費", calculation: .fixedAmount, origin: .orderSource),
            OrderFeeEntry.fixture(name: "金流手續費", origin: .paymentMethod),
        ])
        let state = OrderEditFeature.State(
            original: original,
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )

        // When
        let shouldShowNotice = state.shouldShowFeeSectionRateNotice

        // Then
        #expect(shouldShowNotice)
    }

    /// 驗證手續費區的費用全是固定金額時不顯示百分比輸入說明，即使其他成本區有比例費用也一樣
    @Test
    func shouldShowFeeSectionRateNotice_手續費區只有固定金額_不顯示說明() {
        // Given
        let original = LedgerOrder.fixture(feeEntries: [
            OrderFeeEntry.fixture(name: "平台手續費", calculation: .fixedAmount, origin: .orderSource),
            OrderFeeEntry.fixture(name: "刷卡手續費"),
        ])
        let state = OrderEditFeature.State(
            original: original,
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )

        // When
        let shouldShowNotice = state.shouldShowFeeSectionRateNotice

        // Then
        #expect(shouldShowNotice == false)
    }

    /// 驗證訂單沒有任何費用時，手續費區不顯示百分比輸入說明
    @Test
    func shouldShowFeeSectionRateNotice_沒有費用_不顯示說明() {
        // Given
        let state = OrderEditFeature.State(
            original: LedgerOrder.fixture(feeEntries: []),
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )

        // When
        let shouldShowNotice = state.shouldShowFeeSectionRateNotice

        // Then
        #expect(shouldShowNotice == false)
    }

    /// 驗證其他成本區同時有固定金額與比例費用時，只要有一筆比例費用就顯示百分比輸入說明
    @Test
    func shouldShowOtherCostsRateNotice_其他成本區有比例費用_顯示說明() {
        // Given
        let original = LedgerOrder.fixture(feeEntries: [
            OrderFeeEntry.fixture(name: "包材費", calculation: .fixedAmount, value: 30),
            OrderFeeEntry.fixture(name: "刷卡手續費"),
        ])
        let state = OrderEditFeature.State(
            original: original,
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )

        // When
        let shouldShowNotice = state.shouldShowOtherCostsRateNotice

        // Then
        #expect(shouldShowNotice)
    }

    /// 驗證其他成本區的費用全是固定金額時不顯示百分比輸入說明，即使手續費區有比例費用也一樣
    @Test
    func shouldShowOtherCostsRateNotice_其他成本區只有固定金額_不顯示說明() {
        // Given
        let original = LedgerOrder.fixture(feeEntries: [
            OrderFeeEntry.fixture(name: "包材費", calculation: .fixedAmount, value: 30),
            OrderFeeEntry.fixture(name: "平台手續費", origin: .orderSource),
        ])
        let state = OrderEditFeature.State(
            original: original,
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )

        // When
        let shouldShowNotice = state.shouldShowOtherCostsRateNotice

        // Then
        #expect(shouldShowNotice == false)
    }

    /// 驗證訂單沒有任何費用時，其他成本區不顯示百分比輸入說明
    @Test
    func shouldShowOtherCostsRateNotice_沒有費用_不顯示說明() {
        // Given
        let state = OrderEditFeature.State(
            original: LedgerOrder.fixture(feeEntries: []),
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )

        // When
        let shouldShowNotice = state.shouldShowOtherCostsRateNotice

        // Then
        #expect(shouldShowNotice == false)
    }

    // spectra-scenario: order-editor-options / Adding an other cost offers only fee items not yet on the order
    /// 驗證訂單已有刷卡手續費時，其他成本區可加入的項目不含刷卡手續費，並依名稱排序
    @Test
    func addableFeeItemNames_訂單已有刷卡手續費_不列出已加入的項目() {
        // Given
        let entry = OrderFeeEntry.fixture(name: "刷卡手續費")
        let options = OrderEditOptions(
            feeItems: [
                FeeItemInfo.fixture(name: "平台手續費"),
                FeeItemInfo.fixture(name: "刷卡手續費"),
                FeeItemInfo.fixture(name: "包材費"),
            ],
            calendar: TestEnvironment.fixedCalendar()
        )
        let state = OrderEditFeature.State(
            original: LedgerOrder.fixture(feeEntries: [entry]),
            id: UUID(0),
            options: options,
            currentDate: TestEnvironment.fixedNow
        )

        // When
        let names = state.addableFeeItemNames

        // Then
        #expect(names == ["包材費", "平台手續費"])
    }

    // spectra-scenario: order-editor-options / Adding an other cost offers only fee items not yet on the order
    /// 驗證在費用項目選擇器選定包材費時，加入一筆來源為其他、數值為預設值的包材費，草稿標為已修改
    @Test
    func pickers_選擇費用項目_加入預設值且來源為其他() async {
        // Given
        let options = OrderEditOptions(
            feeItems: [
                FeeItemInfo.fixture(name: "包材費", calculation: .fixedAmount, defaultValue: 30),
            ],
            calendar: TestEnvironment.fixedCalendar()
        )
        let initial = OrderEditFeature.State(
            id: UUID(0),
            options: options,
            currentDate: TestEnvironment.fixedNow
        )
        let expectedEntry = OrderFeeEntry.fixture(name: "包材費", calculation: .fixedAmount, value: 30)
        let store = TestStore(initialState: initial) {
            OrderEditFeature()
        }

        // When
        await store.send(.pickers(.view(.feeItemSelected("包材費"))))

        // Then
        await store.receive(\.pickers.delegate.feeItemSelected, "包材費") {
            $0.draft.feeEntries = [expectedEntry]
        }
        #expect(store.state.isDirty)
    }

    /// 驗證選定的費用項目已在訂單的費用清單內時，草稿維持原樣，不會出現同名的第二筆費用
    @Test
    func pickers_選擇已在清單的費用項目_不重複加入() async {
        // Given
        let entry = OrderFeeEntry.fixture(name: "刷卡手續費", value: Decimal.literal("0.015"))
        let options = OrderEditOptions(
            feeItems: [FeeItemInfo.fixture(name: "刷卡手續費")],
            calendar: TestEnvironment.fixedCalendar()
        )
        let initial = OrderEditFeature.State(
            original: LedgerOrder.fixture(feeEntries: [entry]),
            id: UUID(0),
            options: options,
            currentDate: TestEnvironment.fixedNow
        )
        let store = TestStore(initialState: initial) {
            OrderEditFeature()
        }

        // When
        await store.send(.pickers(.view(.feeItemSelected("刷卡手續費"))))

        // Then
        await store.receive(\.pickers.delegate.feeItemSelected, "刷卡手續費")
        #expect(store.state.draft.feeEntries == [entry])
        #expect(store.state.isDirty == false)
    }

    /// 驗證刪除其他成本區的包材費後，草稿只剩其餘的費用，並標為已修改
    @Test
    func feeDeleted_刪除其他成本_移除該筆並標為已修改() async {
        // Given
        let card = OrderFeeEntry.fixture(name: "刷卡手續費")
        let packaging = OrderFeeEntry.fixture(name: "包材費", calculation: .fixedAmount, value: 30)
        let initial = OrderEditFeature.State(
            original: LedgerOrder.fixture(feeEntries: [card, packaging]),
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )
        let store = TestStore(initialState: initial) {
            OrderEditFeature()
        }

        // When
        await store.send(.view(.feeDeleted("包材費"))) {
            $0.draft.feeEntries = [card]
        }

        // Then
        #expect(store.state.isDirty)
    }

    /// 驗證刪除手續費區帶入的平台手續費後，草稿不再有這筆費用，並標為已修改
    @Test
    func feeDeleted_刪除訂單來源帶入的費用_移除該筆並標為已修改() async {
        // Given
        let platform = OrderFeeEntry.fixture(name: "平台手續費", origin: .orderSource)
        let initial = OrderEditFeature.State(
            original: LedgerOrder.fixture(feeEntries: [platform]),
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )
        let store = TestStore(initialState: initial) {
            OrderEditFeature()
        }

        // When
        await store.send(.view(.feeDeleted("平台手續費"))) {
            $0.draft.feeEntries = []
        }

        // Then
        #expect(store.state.isDirty)
    }

    /// 驗證刪除正在編輯數值的費用時，鍵盤焦點一併清除，不會留在已經消失的欄位
    @Test
    func feeDeleted_刪除聚焦中的費用_清除焦點() async {
        // Given
        let packaging = OrderFeeEntry.fixture(name: "包材費", calculation: .fixedAmount, value: 30)
        var initial = OrderEditFeature.State(
            original: LedgerOrder.fixture(feeEntries: [packaging]),
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )
        initial.focusedField = .feeValue(name: "包材費")
        let store = TestStore(initialState: initial) {
            OrderEditFeature()
        }

        // When
        await store.send(.view(.feeDeleted("包材費"))) {
            $0.draft.feeEntries = []
            $0.focusedField = nil
        }

        // Then
        #expect(store.state.focusedField == nil)
    }

    /// 驗證費用數值欄讀到的數值：比例費用為百分比，固定金額為原金額，名稱不在清單時為零
    @Test
    func feeInputValue_比例與固定金額費用_回傳百分比與金額() {
        // Given
        let state = OrderEditFeature.State(
            original: LedgerOrder.fixture(feeEntries: [
                OrderFeeEntry.fixture(name: "刷卡手續費", value: Decimal.literal("0.015")),
                OrderFeeEntry.fixture(name: "包材費", calculation: .fixedAmount, value: 60),
            ]),
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )

        // When
        let values = ["刷卡手續費", "包材費", "不存在的費用"].map {
            state.feeInputValue(named: $0)
        }

        // Then
        #expect(values == [Decimal.literal("1.5"), 60, 0])
    }

    /// 驗證修改的費用名稱不在清單內時，草稿維持原樣，不標為已修改
    @Test
    func feeValueChanged_名稱不在清單_草稿不變且未修改() async {
        // Given
        let card = OrderFeeEntry.fixture(name: "刷卡手續費", value: Decimal.literal("0.015"))
        let initial = OrderEditFeature.State(
            original: LedgerOrder.fixture(feeEntries: [card]),
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )
        let store = TestStore(initialState: initial) {
            OrderEditFeature()
        }

        // When
        await store.send(.view(.feeValueChanged(name: "不存在的費用", value: 5)))

        // Then
        #expect(store.state.draft.feeEntries == [card])
        #expect(store.state.isDirty == false)
    }

    /// 驗證新訂單開啟時帶入主檔中標為套用於新訂單的費用項目，數值取預設值、來源為其他，且表單尚未被修改
    @Test
    func init_新訂單_帶入自動帶入的費用項目() {
        // Given
        let options = OrderEditOptions(
            feeItems: [
                FeeItemInfo.fixture(
                    name: "刷卡手續費",
                    defaultValue: Decimal.literal("0.015"),
                    appliesToNewOrders: true
                ),
                FeeItemInfo.fixture(name: "包材費", calculation: .fixedAmount, defaultValue: 30),
            ],
            calendar: TestEnvironment.fixedCalendar()
        )
        let expectedEntry = OrderFeeEntry.fixture(name: "刷卡手續費", value: Decimal.literal("0.015"))

        // When
        let state = OrderEditFeature.State(
            id: UUID(0),
            options: options,
            currentDate: TestEnvironment.fixedNow
        )

        // Then
        #expect(state.draft.feeEntries == [expectedEntry])
        #expect(state.isDirty == false)
    }

    /// 驗證開啟既有訂單時沿用訂單存的費用，不因主檔有套用於新訂單的項目而加入
    @Test
    func init_既有訂單_沿用訂單的費用清單() {
        // Given
        let platform = OrderFeeEntry.fixture(name: "平台手續費", origin: .orderSource)
        let options = OrderEditOptions(
            feeItems: [FeeItemInfo.fixture(name: "刷卡手續費", appliesToNewOrders: true)],
            calendar: TestEnvironment.fixedCalendar()
        )

        // When
        let state = OrderEditFeature.State(
            original: LedgerOrder.fixture(feeEntries: [platform]),
            id: UUID(0),
            options: options,
            currentDate: TestEnvironment.fixedNow
        )

        // Then
        #expect(state.draft.feeEntries == [platform])
    }

    /// 驗證焦點在費用數值欄時，判定為使用數字鍵盤的欄位
    @Test
    func isNumericFieldFocused_聚焦費用數值欄_判定為數字欄位() {
        // Given
        var state = OrderEditFeature.State(id: UUID(0), currentDate: TestEnvironment.fixedNow)
        state.focusedField = .feeValue(name: "平台手續費")

        // When
        let isNumericFieldFocused = state.isNumericFieldFocused

        // Then
        #expect(isNumericFieldFocused)
    }
}
