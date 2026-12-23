//
//  FeeItemEditFormFeatureTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `FeeItemEditFormFeature` 的單元測試，涵蓋草稿與基準欄位、送出前的預檢、撞名的合併確認與捨棄確認
@MainActor
struct FeeItemEditFormFeatureTests {

    // MARK: - Properties

    /// 平台手續費，比例 5%，收款金額為基準，無條件進位
    private let platformFee = FeeItemInfo(
        name: "平台手續費",
        calculation: .rate,
        rateBase: .chargedAmount,
        rounding: .roundUp,
        defaultValue: Decimal.literal("0.05"),
        appliesToNewOrders: false
    )

    /// 包材費，固定金額 30，新訂單自動帶入
    private let packagingFee = FeeItemInfo(
        name: "包材費",
        calculation: .fixedAmount,
        rateBase: .chargedAmount,
        rounding: .unrounded,
        defaultValue: Decimal.literal("30"),
        appliesToNewOrders: true
    )

    /// 運費，固定金額 15，不自動帶入
    private let shippingFee = FeeItemInfo(
        name: "運費",
        calculation: .fixedAmount,
        rateBase: .chargedAmount,
        rounding: .unrounded,
        defaultValue: Decimal.literal("15"),
        appliesToNewOrders: false
    )

    /// 蝦皮的訂單來源設定，引用平台手續費
    private let shopee = OrderSourceInfo(
        name: "蝦皮",
        fees: [
            FeeItemValue(feeItemName: "平台手續費", value: Decimal.literal("0.05")),
        ],
        acceptedPaymentMethods: []
    )

    /// 合併確認框的標題、合併選項與取消按鈕
    private let mergeConfirmation = AlertState<FeeItemEditFormFeature.Destination.Alert> {
        TextState("orders.lookup.label.feeItemMergeTitle")
    } actions: {
        ButtonState(action: .mergeKeepingExisting) {
            TextState("orders.lookup.label.mergeKeepExisting")
        }
        ButtonState(action: .mergeUsingEdited) {
            TextState("orders.lookup.label.mergeUseEdited")
        }
        ButtonState(role: .cancel) {
            TextState("common.action.cancel")
        }
    } message: {
        TextState("orders.lookup.message.feeItemMergeNotice")
    }

    /// 捨棄確認框的標題、捨棄選項與繼續編輯按鈕
    private let discardConfirmation = AlertState<FeeItemEditFormFeature.Destination.Alert> {
        TextState("orders.list.label.discardChanges")
    } actions: {
        ButtonState(role: .destructive, action: .discardChanges) {
            TextState("orders.list.label.discardChanges")
        }
        ButtonState(role: .cancel) {
            TextState("orders.list.label.keepEditing")
        }
    } message: {
        TextState("orders.lookup.message.itemHasUnsaved")
    }

    /// 驗證新增表單開啟時，草稿為預設值且沒有未儲存的變更
    @Test
    func init_新增表單_草稿為預設值() {
        // Given

        // When
        let state = FeeItemEditFormFeature.State(original: nil, catalog: catalog)
        let isDirty = state.isDirty

        // Then
        #expect(state.draftName == "")
        #expect(state.draftCalculation == .fixedAmount)
        #expect(state.draftRounding == .unrounded)
        #expect(state.draftValue == 0)
        #expect(state.draftAppliesToNewOrders == false)
        #expect(isDirty == false)
    }

    /// 驗證編輯比例費用時，預設值以百分比顯示，5% 顯示為 5
    @Test
    func init_編輯比例費用_預設值以百分比顯示() {
        // Given

        // When
        let state = FeeItemEditFormFeature.State(original: platformFee, catalog: catalog)
        let draftValue = state.draftValue

        // Then
        #expect(draftValue == Decimal.literal("5"))
        #expect(state.draftCalculation == .rate)
        #expect(state.draftRounding == .roundUp)
    }

    /// 驗證算法切換為比例時，比例基準欄位顯示
    ///
    /// - Note: 畫面綁定 `$store.draftCalculation`
    @Test
    func binding_算法切換為比例_顯示比例基準() async {
        // Given
        let store = TestStore(
            initialState: FeeItemEditFormFeature.State(original: nil, catalog: catalog)
        ) {
            FeeItemEditFormFeature()
        }

        // When
        await store.send(\.binding.draftCalculation, .rate) {
            $0.draftCalculation = .rate
        }

        // Then
        #expect(store.state.shouldShowRateBase)
    }

    /// 驗證算法切換為固定金額時，比例基準欄位隱藏
    ///
    /// - Note: 畫面綁定 `$store.draftCalculation`
    @Test
    func binding_算法切換為固定金額_隱藏比例基準() async {
        // Given
        let store = TestStore(
            initialState: FeeItemEditFormFeature.State(original: platformFee, catalog: catalog)
        ) {
            FeeItemEditFormFeature()
        }

        // When
        await store.send(\.binding.draftCalculation, .fixedAmount) {
            $0.draftCalculation = .fixedAmount
        }

        // Then
        #expect(store.state.shouldShowRateBase == false)
    }

    /// 驗證新增時名稱只有空白，按下儲存後表單不送出，並在表單上顯示名稱錯誤
    @Test
    func saveButtonTapped_名稱只有空白_留在表單並顯示名稱錯誤() async {
        // Given
        var initial = FeeItemEditFormFeature.State(original: nil, catalog: catalog)
        initial.draftName = "   "
        let store = TestStore(initialState: initial) {
            FeeItemEditFormFeature()
        }

        // When
        await store.send(.view(.saveButtonTapped)) {
            $0.rejection = .invalidValue(.emptyName)
        }

        // Then
        #expect(store.state.rejection == .invalidValue(.emptyName))
    }

    // spectra-scenario: lookup-management / Invalid values keep the editor open
    /// 驗證比例輸入 120% 後按下儲存，費用項目不送出，表單保留並顯示比例範圍的錯誤
    @Test
    func saveButtonTapped_比例超過百分之百_留在表單並顯示比例錯誤() async {
        // Given
        var initial = FeeItemEditFormFeature.State(original: platformFee, catalog: catalog)
        initial.draftValue = Decimal.literal("120")
        let store = TestStore(initialState: initial) {
            FeeItemEditFormFeature()
        }

        // When
        await store.send(.view(.saveButtonTapped)) {
            $0.rejection = .invalidValue(.rateOutOfRange)
        }

        // Then
        #expect(store.state.rejection == .invalidValue(.rateOutOfRange))
    }

    /// 驗證固定金額輸入負數後按下儲存，表單保留並顯示金額錯誤
    @Test
    func saveButtonTapped_固定金額為負數_留在表單並顯示金額錯誤() async {
        // Given
        var initial = FeeItemEditFormFeature.State(original: nil, catalog: catalog)
        initial.draftName = "郵資"
        initial.draftValue = Decimal.literal("-1")
        let store = TestStore(initialState: initial) {
            FeeItemEditFormFeature()
        }

        // When
        await store.send(.view(.saveButtonTapped)) {
            $0.rejection = .invalidValue(.negativeFixedAmount)
        }

        // Then
        #expect(store.state.rejection == .invalidValue(.negativeFixedAmount))
    }

    /// 驗證新增時輸入的名稱與既有費用項目相同，按下儲存後表單保留並顯示名稱已存在
    @Test
    func saveButtonTapped_新增時名稱與既有費用項目相同_留在表單並顯示名稱已存在() async {
        // Given
        var initial = FeeItemEditFormFeature.State(original: nil, catalog: catalog)
        initial.draftName = "運費"
        let store = TestStore(initialState: initial) {
            FeeItemEditFormFeature()
        }

        // When
        await store.send(.view(.saveButtonTapped)) {
            $0.rejection = .nameAlreadyUsed
        }

        // Then
        #expect(store.state.rejection == .nameAlreadyUsed)
    }

    // spectra-scenario: lookup-management / A referenced fee item keeps its calculation
    /// 驗證被訂單來源引用的費用項目改成固定金額後按下儲存，表單保留並列出引用它的訂單來源
    @Test
    func saveButtonTapped_被訂單來源引用時改算法_留在表單並列出引用的訂單來源() async {
        // Given
        var initial = FeeItemEditFormFeature.State(original: platformFee, catalog: catalog)
        initial.draftCalculation = .fixedAmount
        let store = TestStore(initialState: initial) {
            FeeItemEditFormFeature()
        }

        // When
        await store.send(.view(.saveButtonTapped)) {
            $0.rejection = .calculationLocked(referencingOrderSources: ["蝦皮"])
        }

        // Then
        #expect(store.state.rejection == .calculationLocked(referencingOrderSources: ["蝦皮"]))
    }

    /// 驗證被引用的「平台手續費」改名撞到算法不同的「運費」時，按下儲存後不出合併確認，表單列出引用的訂單來源
    @Test
    func saveButtonTapped_改名撞名且算法不同被引用_拒絕合併且不出確認框() async {
        // Given
        var initial = FeeItemEditFormFeature.State(original: platformFee, catalog: catalog)
        initial.draftName = "運費"
        let store = TestStore(initialState: initial) {
            FeeItemEditFormFeature()
        }

        // When
        await store.send(.view(.saveButtonTapped)) {
            $0.rejection = .calculationLocked(referencingOrderSources: ["蝦皮"])
        }

        // Then
        #expect(store.state.destination?.alert == nil)
    }

    /// 驗證改名撞名同時修改被引用的算法時，按下儲存後不出合併確認，表單列出引用的訂單來源
    @Test
    func saveButtonTapped_改名撞名且修改被引用的算法_拒絕合併且不出確認框() async {
        // Given
        var initial = FeeItemEditFormFeature.State(original: platformFee, catalog: catalog)
        initial.draftName = "運費"
        initial.draftCalculation = .fixedAmount
        let store = TestStore(initialState: initial) {
            FeeItemEditFormFeature()
        }

        // When
        await store.send(.view(.saveButtonTapped)) {
            $0.rejection = .calculationLocked(referencingOrderSources: ["蝦皮"])
        }

        // Then
        #expect(store.state.destination?.alert == nil)
    }

    // spectra-scenario: lookup-management / Merging fee items with different calculations is refused while referenced
    /// 驗證沒被引用的固定金額「平台費」改名為被蝦皮引用的比例「平台手續費」時，按下儲存後不出合併確認，表單列出蝦皮
    @Test
    func saveButtonTapped_改名撞到被引用且算法不同的既有名稱_拒絕合併且不出確認框() async {
        // Given
        let fixedPlatformFee = FeeItemInfo(
            name: "平台費",
            calculation: .fixedAmount,
            rateBase: .chargedAmount,
            rounding: .unrounded,
            defaultValue: Decimal.literal("10"),
            appliesToNewOrders: false
        )
        var initial = FeeItemEditFormFeature.State(
            original: fixedPlatformFee,
            catalog: LookupCatalog(
                orderSourceInfos: [shopee],
                feeItems: [fixedPlatformFee, platformFee]
            )
        )
        initial.draftName = "平台手續費"
        let store = TestStore(initialState: initial) {
            FeeItemEditFormFeature()
        }

        // When
        await store.send(.view(.saveButtonTapped)) {
            $0.rejection = .calculationLocked(referencingOrderSources: ["蝦皮"])
        }

        // Then
        #expect(store.state.destination?.alert == nil)
    }

    // spectra-scenario: lookup-management / A merge that would change a referenced calculation through the editor is refused
    /// 驗證沒被引用的比例「平台費」改名為被蝦皮引用的「平台手續費」並改成固定金額時，按下儲存後不出合併確認，表單列出蝦皮
    @Test
    func saveButtonTapped_改名撞到被引用的既有名稱並改算法_拒絕合併且不出確認框() async {
        // Given
        let basicPlatformFee = FeeItemInfo(
            name: "平台費",
            calculation: .rate,
            rateBase: .chargedAmount,
            rounding: .roundUp,
            defaultValue: Decimal.literal("0.01"),
            appliesToNewOrders: false
        )
        var initial = FeeItemEditFormFeature.State(
            original: basicPlatformFee,
            catalog: LookupCatalog(
                orderSourceInfos: [shopee],
                feeItems: [basicPlatformFee, platformFee]
            )
        )
        initial.draftName = "平台手續費"
        initial.draftCalculation = .fixedAmount
        let store = TestStore(initialState: initial) {
            FeeItemEditFormFeature()
        }

        // When
        await store.send(.view(.saveButtonTapped)) {
            $0.rejection = .calculationLocked(referencingOrderSources: ["蝦皮"])
        }

        // Then
        #expect(store.state.destination?.alert == nil)
    }

    /// 驗證改名撞名且沒有訂單來源引用時，按下儲存後呈現單一合併確認框，說明名稱已存在並提供三個動作
    @Test
    func saveButtonTapped_改名撞名可合併_呈現單一確認框() async {
        // Given
        var initial = FeeItemEditFormFeature.State(original: packagingFee, catalog: catalog)
        initial.draftName = "運費"
        let store = TestStore(initialState: initial) {
            FeeItemEditFormFeature()
        }

        // When
        await store.send(.view(.saveButtonTapped)) {
            $0.destination = .alert(mergeConfirmation)
        }

        // Then
        #expect(store.state.destination?.alert == mergeConfirmation)
    }

    // spectra-scenario: lookup-management / Add a fee item
    /// 驗證新增表單輸入名稱與數值後按下儲存，送出的費用項目數值與設定與輸入相同
    @Test
    func saveButtonTapped_新增有效的費用項目_送出費用項目() async {
        // Given
        var initial = FeeItemEditFormFeature.State(
            original: nil,
            catalog: LookupCatalog(orderSourceInfos: [shopee], feeItems: [platformFee, shippingFee])
        )
        initial.draftName = "包材費"
        initial.draftValue = Decimal.literal("30")
        initial.draftAppliesToNewOrders = true
        let store = TestStore(initialState: initial) {
            FeeItemEditFormFeature()
        }

        // When
        await store.send(.view(.saveButtonTapped))

        // Then
        await store.receive(
            \.delegate,
            .saved(FeeItemEditSubmission(originalName: nil, item: packagingFee, collision: .refuse))
        )
    }

    /// 驗證比例以百分比輸入後按下儲存，送出的預設值為小數，5 存為 0.05
    @Test
    func saveButtonTapped_比例以百分比輸入_送出小數預設值() async {
        // Given
        var initial = FeeItemEditFormFeature.State(original: nil, catalog: catalog)
        initial.draftName = "金流費"
        initial.draftCalculation = .rate
        initial.draftValue = Decimal.literal("5")
        let store = TestStore(initialState: initial) {
            FeeItemEditFormFeature()
        }

        // When
        await store.send(.view(.saveButtonTapped))

        // Then
        await store.receive(
            \.delegate,
            .saved(
                FeeItemEditSubmission(
                    originalName: nil,
                    item: FeeItemInfo(
                        name: "金流費",
                        calculation: .rate,
                        rateBase: .chargedAmount,
                        rounding: .unrounded,
                        defaultValue: Decimal.literal("0.05"),
                        appliesToNewOrders: false
                    ),
                    collision: .refuse
                )
            )
        )
    }

    // spectra-scenario: lookup-management / A rate with three percentage decimals
    /// 驗證比例輸入超過兩位小數時捨入到百分比兩位，3.666 存為 0.0367
    @Test
    func saveButtonTapped_比例超過兩位小數_捨入到百分比兩位() async {
        // Given
        var initial = FeeItemEditFormFeature.State(original: nil, catalog: catalog)
        initial.draftName = "海外手續費"
        initial.draftCalculation = .rate
        initial.draftValue = Decimal.literal("3.666")
        let store = TestStore(initialState: initial) {
            FeeItemEditFormFeature()
        }

        // When
        await store.send(.view(.saveButtonTapped))

        // Then
        await store.receive(
            \.delegate,
            .saved(
                FeeItemEditSubmission(
                    originalName: nil,
                    item: overseasFee(rate: "0.0367"),
                    collision: .refuse
                )
            )
        )
    }

    // spectra-scenario: lookup-management / Changing the calculation of an entered value to a rate
    /// 驗證先以固定金額輸入 3.666 再把算法改成比例時，同樣捨入為 0.0367
    @Test
    func binding_輸入後才改為比例_捨入到百分比兩位() async {
        // Given
        var initial = FeeItemEditFormFeature.State(original: nil, catalog: catalog)
        initial.draftName = "海外手續費"
        initial.draftValue = Decimal.literal("3.666")
        let store = TestStore(initialState: initial) {
            FeeItemEditFormFeature()
        }

        // When
        await store.send(\.binding.draftCalculation, .rate) {
            $0.draftCalculation = .rate
        }

        // Then
        #expect(store.state.candidate == overseasFee(rate: "0.0367"))
    }

    // spectra-scenario: lookup-management / A rate stored earlier is not rewritten
    /// 驗證既有的 3.666% 只改名稱時維持原值，開啟表單也不算有未儲存的變更
    @Test
    func binding_既有費率超過兩位小數_只改名稱時維持原值() async {
        // Given
        let original = overseasFee(rate: "0.03666")
        let store = TestStore(
            initialState: FeeItemEditFormFeature.State(original: original, catalog: catalog)
        ) {
            FeeItemEditFormFeature()
        }
        let wasDirtyBeforeEditing = store.state.isDirty

        // When
        await store.send(\.binding.draftName, "國外手續費") {
            $0.draftName = "國外手續費"
        }

        // Then
        #expect(wasDirtyBeforeEditing == false)
        #expect(store.state.candidate.name == "國外手續費")
        #expect(store.state.candidate.defaultValue == Decimal.literal("0.03666"))
    }

    // spectra-scenario: lookup-management / A rate stored earlier is not rewritten
    /// 驗證既有的 3.666% 改成別的數值後再改回 3.666，或算法切到固定金額再切回比例，都維持原值且不算有未儲存的變更
    @Test
    func candidate_既有費率改動後改回相同數值_維持原值() {
        // Given
        let original = overseasFee(rate: "0.03666")
        var retyped = FeeItemEditFormFeature.State(original: original, catalog: catalog)
        var recalculated = FeeItemEditFormFeature.State(original: original, catalog: catalog)

        // When
        retyped.draftValue = 5
        retyped.draftValue = Decimal.literal("3.666")
        recalculated.draftCalculation = .fixedAmount
        recalculated.draftCalculation = .rate

        // Then
        #expect(retyped.candidate.defaultValue == Decimal.literal("0.03666"))
        #expect(retyped.isDirty == false)
        #expect(recalculated.candidate.defaultValue == Decimal.literal("0.03666"))
        #expect(recalculated.isDirty == false)
    }

    /// 驗證把既有的 3.666% 改輸入成畫面顯示的 3.67 時算未儲存的變更，存為 0.0367
    @Test
    func candidate_既有費率改成畫面顯示的兩位小數_算未儲存的變更() {
        // Given
        var state = FeeItemEditFormFeature.State(
            original: overseasFee(rate: "0.03666"),
            catalog: catalog
        )

        // When
        state.draftValue = Decimal.literal("3.67")

        // Then
        #expect(state.candidate.defaultValue == Decimal.literal("0.0367"))
        #expect(state.isDirty)
    }

    // spectra-scenario: lookup-management / A rate that rounds into the allowed range
    /// 驗證範圍以捨入後的比例判斷，輸入 100.004 時送出 100%
    @Test
    func saveButtonTapped_比例捨入後剛好百分之百_送出費用項目() async {
        // Given
        var initial = FeeItemEditFormFeature.State(original: nil, catalog: catalog)
        initial.draftName = "海外手續費"
        initial.draftCalculation = .rate
        initial.draftValue = Decimal.literal("100.004")
        let store = TestStore(initialState: initial) {
            FeeItemEditFormFeature()
        }

        // When
        await store.send(.view(.saveButtonTapped))

        // Then
        await store.receive(
            \.delegate,
            .saved(
                FeeItemEditSubmission(
                    originalName: nil,
                    item: overseasFee(rate: "1"),
                    collision: .refuse
                )
            )
        )
    }

    // spectra-scenario: lookup-management / A fixed amount keeps its decimals
    /// 驗證固定金額不捨入，30.555 原樣存下
    @Test
    func candidate_固定金額超過兩位小數_維持原值() {
        // Given
        var state = FeeItemEditFormFeature.State(original: packagingFee, catalog: catalog)

        // When
        state.draftValue = Decimal.literal("30.555")

        // Then
        #expect(state.candidate.defaultValue == Decimal.literal("30.555"))
    }

    /// 驗證編輯既有費用項目且名稱不變時，送出的內容保留原名稱，且沒有撞名處理
    @Test
    func saveButtonTapped_編輯名稱不變_送出原名稱且不撞名() async {
        // Given
        var initial = FeeItemEditFormFeature.State(original: platformFee, catalog: catalog)
        initial.draftValue = Decimal.literal("6")
        let store = TestStore(initialState: initial) {
            FeeItemEditFormFeature()
        }

        // When
        await store.send(.view(.saveButtonTapped))

        // Then
        await store.receive(
            \.delegate,
            .saved(
                FeeItemEditSubmission(
                    originalName: "平台手續費",
                    item: FeeItemInfo(
                        name: "平台手續費",
                        calculation: .rate,
                        rateBase: .chargedAmount,
                        rounding: .roundUp,
                        defaultValue: Decimal.literal("0.06"),
                        appliesToNewOrders: false
                    ),
                    collision: .refuse
                )
            )
        )
    }

    /// 驗證合併確認框選擇保留既有設定，表單關閉確認框並以保留既有設定送出
    @Test
    func destination_選擇合併並保留既有設定_送出保留既有設定的撞名處理() async {
        // Given
        var initial = FeeItemEditFormFeature.State(original: packagingFee, catalog: catalog)
        initial.draftName = "運費"
        initial.destination = .alert(mergeConfirmation)
        let store = TestStore(initialState: initial) {
            FeeItemEditFormFeature()
        }

        // When
        await store.send(.destination(.presented(.alert(.mergeKeepingExisting)))) {
            $0.destination = nil
        }

        // Then
        await store.receive(
            \.delegate,
            .saved(
                FeeItemEditSubmission(
                    originalName: "包材費",
                    item: FeeItemInfo(
                        name: "運費",
                        calculation: .fixedAmount,
                        rateBase: .chargedAmount,
                        rounding: .unrounded,
                        defaultValue: Decimal.literal("30"),
                        appliesToNewOrders: true
                    ),
                    collision: .mergeKeepingExisting
                )
            )
        )
    }

    /// 驗證合併確認框選擇改用新設定，表單關閉確認框並以新設定送出
    @Test
    func destination_選擇合併並改用新設定_送出改用新設定的撞名處理() async {
        // Given
        var initial = FeeItemEditFormFeature.State(original: packagingFee, catalog: catalog)
        initial.draftName = "運費"
        initial.destination = .alert(mergeConfirmation)
        let store = TestStore(initialState: initial) {
            FeeItemEditFormFeature()
        }

        // When
        await store.send(.destination(.presented(.alert(.mergeUsingEdited)))) {
            $0.destination = nil
        }

        // Then
        await store.receive(
            \.delegate,
            .saved(
                FeeItemEditSubmission(
                    originalName: "包材費",
                    item: FeeItemInfo(
                        name: "運費",
                        calculation: .fixedAmount,
                        rateBase: .chargedAmount,
                        rounding: .unrounded,
                        defaultValue: Decimal.literal("30"),
                        appliesToNewOrders: true
                    ),
                    collision: .mergeUsingEdited
                )
            )
        )
    }

    // spectra-scenario: lookup-management / Declining the merge changes nothing
    /// 驗證合併確認框選擇取消，確認框關閉、表單保留且不送出任何結果
    @Test
    func destination_選擇取消_留在表單且不送出() async {
        // Given
        var initial = FeeItemEditFormFeature.State(original: packagingFee, catalog: catalog)
        initial.draftName = "運費"
        initial.destination = .alert(mergeConfirmation)
        let store = TestStore(initialState: initial) {
            FeeItemEditFormFeature()
        }

        // When
        await store.send(.destination(.dismiss)) {
            $0.destination = nil
        }

        // Then
        #expect(store.state.draftName == "運費")
    }

    /// 驗證有未儲存的變更時按下取消，呈現捨棄或繼續編輯的確認框
    @Test
    func cancelButtonTapped_有未儲存的變更_呈現捨棄確認() async {
        // Given
        var initial = FeeItemEditFormFeature.State(original: platformFee, catalog: catalog)
        initial.draftName = "平台費"
        let store = TestStore(initialState: initial) {
            FeeItemEditFormFeature()
        }

        // When
        await store.send(.view(.cancelButtonTapped)) {
            $0.destination = .alert(discardConfirmation)
        }

        // Then
        #expect(store.state.destination?.alert == discardConfirmation)
    }

    /// 驗證沒有未儲存的變更時按下取消，表單直接關閉
    @Test
    func cancelButtonTapped_沒有未儲存的變更_關閉表單() async {
        // Given
        let isDismissed = LockIsolated(false)
        let store = TestStore(
            initialState: FeeItemEditFormFeature.State(original: platformFee, catalog: catalog)
        ) {
            FeeItemEditFormFeature()
        } withDependencies: {
            $0.dismiss = DismissEffect {
                isDismissed.setValue(true)
            }
        }

        // When
        await store.send(.view(.cancelButtonTapped))

        // Then
        await store.finish()
        #expect(isDismissed.value)
    }

    /// 驗證捨棄確認選擇捨棄變更後，確認框關閉並關閉表單
    @Test
    func destination_確認捨棄變更_關閉表單() async {
        // Given
        let isDismissed = LockIsolated(false)
        var initial = FeeItemEditFormFeature.State(original: platformFee, catalog: catalog)
        initial.draftName = "平台費"
        initial.destination = .alert(discardConfirmation)
        let store = TestStore(initialState: initial) {
            FeeItemEditFormFeature()
        } withDependencies: {
            $0.dismiss = DismissEffect {
                isDismissed.setValue(true)
            }
        }

        // When
        await store.send(.destination(.presented(.alert(.discardChanges)))) {
            $0.destination = nil
        }

        // Then
        await store.finish()
        #expect(isDismissed.value)
    }
}

// MARK: - Private Method

private extension FeeItemEditFormFeatureTests {

    /// 表單開啟時的主檔目錄，蝦皮引用平台手續費，三個費用項目
    var catalog: LookupCatalog {
        LookupCatalog(
            orderSourceInfos: [shopee],
            feeItems: [packagingFee, platformFee, shippingFee]
        )
    }

    /// 建立海外手續費，比例，收款金額為基準，不處理尾數，不自動帶入
    ///
    /// - Parameter rate: 比例的小數字串
    /// - Returns: 費用項目
    func overseasFee(rate: String) -> FeeItemInfo {
        FeeItemInfo(
            name: "海外手續費",
            calculation: .rate,
            rateBase: .chargedAmount,
            rounding: .unrounded,
            defaultValue: Decimal.literal(rate),
            appliesToNewOrders: false
        )
    }
}
