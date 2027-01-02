//
//  OrderEditViewStateFocusTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// 訂單表單焦點規則的單元測試，涵蓋第一次自動聚焦、離開編輯、開啟選擇器、新增選項頁與輸入欄移除
///
/// - Note: 由真的 Store 觸發的焦點變化在 `OrderEditStoreFactoryFocusTests`
struct OrderEditViewStateFocusTests {

    // spectra-scenario: text-input-ergonomics / New order focuses the first field
    /// 驗證空白訂單讀好、第一次可以編輯時聚焦客戶名稱
    @Test("空白訂單讀好後聚焦客戶名稱")
    func resolvedFocus_空白訂單讀好_聚焦客戶名稱() {
        // Given
        let loading = OrderEditViewState.makeSample(phase: .loading, editor: nil)
        let ready = OrderEditViewState.makeSample()

        // When
        let focus = ready.resolvedFocus(from: loading, current: nil)

        // Then
        #expect(focus == .customerName)
        #expect(ready.initialFocus == .customerName)
    }

    /// 驗證既有訂單讀好後不聚焦，由使用者自己決定要改哪一欄
    @Test("既有訂單讀好後不搶走焦點")
    func resolvedFocus_既有訂單讀好_沒有焦點() {
        // Given
        let loading = OrderEditViewState.makeSample(
            phase: .loading,
            isNewOrder: false,
            editor: nil
        )
        let ready = OrderEditViewState.makeSample(isNewOrder: false)

        // When
        let focus = ready.resolvedFocus(from: loading, current: nil)

        // Then
        #expect(focus == nil)
        #expect(ready.initialFocus == nil)
    }

    /// 驗證還在讀取時沒有焦點
    @Test("讀取中沒有焦點")
    func initialFocus_讀取中_沒有焦點() {
        // Given
        let loading = OrderEditViewState.makeSample(phase: .loading, editor: nil)

        // When
        let focus = loading.initialFocus

        // Then
        #expect(focus == nil)
    }

    /// 驗證開啟選擇器時收起鍵盤，返回表單後不再自動聚焦客戶名稱
    @Test("從選擇器返回後不重新聚焦")
    func resolvedFocus_從選擇器返回_沒有焦點() {
        // Given
        let form = OrderEditViewState.makeSample()
        let picker = OrderEditViewState.makeSample(presentedPicker: .orderSource)

        // When
        let whilePicking = picker.resolvedFocus(from: form, current: .customerName)
        let afterReturning = form.resolvedFocus(from: picker, current: whilePicking)

        // Then
        #expect(whilePicking == nil)
        #expect(afterReturning == nil)
    }

    /// 驗證新增選項頁出現時聚焦名稱欄，之後鍵盤收起或焦點移開時不搶回
    @Test("新增選項頁出現時聚焦名稱欄")
    func resolvedFocus_新增選項頁出現_聚焦名稱欄() {
        // Given
        let picker = OrderEditViewState.makeSample(presentedPicker: .category)
        let adding = OrderEditViewState.makeSample(
            presentedPicker: .category,
            addOption: OrderEditAddOption(kind: .category, hasFailed: false)
        )

        // When
        let onAppear = adding.resolvedFocus(from: picker, current: nil)
        let afterKeyboardDismissed = adding.resolvedFocus(from: adding, current: nil)
        let whileTyping = adding.resolvedFocus(from: adding, current: .newOptionName)
        let otherField = adding.resolvedFocus(from: adding, current: .customerName)

        // Then
        #expect(onAppear == .newOptionName)
        #expect(afterKeyboardDismissed == nil)
        #expect(whileTyping == .newOptionName)
        #expect(otherField == nil)
    }

    /// 驗證新增選項頁關閉後清除名稱欄的焦點
    @Test("新增選項頁關閉後清除焦點")
    func resolvedFocus_新增選項頁關閉_清除焦點() {
        // Given
        let adding = OrderEditViewState.makeSample(
            presentedPicker: .category,
            addOption: OrderEditAddOption(kind: .category, hasFailed: false)
        )
        let picker = OrderEditViewState.makeSample(presentedPicker: .category)
        let form = OrderEditViewState.makeSample()

        // When
        let backToPicker = picker.resolvedFocus(from: adding, current: .newOptionName)
        let backToForm = form.resolvedFocus(from: adding, current: .newOptionName)

        // Then
        #expect(backToPicker == nil)
        #expect(backToForm == nil)
    }

    /// 驗證儲存途中、關閉與不能編輯的階段都收起鍵盤，衝突後以最新內容繼續時不自動聚焦
    @Test("離開編輯時收起鍵盤，繼續編輯時不自動聚焦")
    func resolvedFocus_離開編輯_沒有焦點() {
        // Given
        let editing = OrderEditViewState.makeSample()
        let conflict = OrderEditViewState.makeSample(phase: .conflict(fields: []))
        let phases: [OrderEditViewState.Phase] = [
            .loading,
            .saving,
            .saved,
            .closed,
            .missing,
            .loadFailed,
            .conflict(fields: []),
            .deleted,
            .sourcesChanged,
        ]

        // When
        let focus = phases.map {
            OrderEditViewState.makeSample(phase: $0)
                .resolvedFocus(from: editing, current: .notes)
        }
        let afterContinuing = editing.resolvedFocus(from: conflict, current: nil)

        // Then
        #expect(focus == Array(repeating: nil, count: phases.count))
        #expect(afterContinuing == nil)
    }

    /// 驗證輸入欄還在時焦點不動，詢問要不要捨棄修改時也不動
    @Test("輸入欄還在時焦點不動")
    func resolvedFocus_輸入欄還在_焦點不動() {
        // Given
        let previous = OrderEditViewState.makeSample(editor: makeEditor())
        let asking = OrderEditViewState.makeSample(
            editor: makeEditor(),
            isDiscardConfirmationPresented: true
        )
        let fields: [OrderEditViewState.FocusedField] = [
            .customerName,
            .chargedAmount,
            .cardlessDeduction,
            .cardlessSupplement,
            .itemCost,
            .foreignDomesticShipping,
            .internationalShipping,
            .domesticShipping,
            .feeValue(name: "平台手續費"),
            .feeValue(name: "包材費"),
            .itemName(id: "item-1"),
            .itemUnitPrice(id: "item-1"),
            .notes,
        ]

        // When
        let kept = fields.map { asking.resolvedFocus(from: previous, current: $0) }

        // Then
        #expect(kept == fields)
    }

    /// 驗證費用、商品與無卡欄位移除後清除焦點，數值讀不懂而不能輸入時也清除
    @Test("輸入欄移除或不能輸入後清除焦點")
    func resolvedFocus_輸入欄移除_清除焦點() {
        // Given
        let previous = OrderEditViewState.makeSample(editor: makeEditor())
        var editor = makeEditor()
        editor.form.sourceFees = []
        editor.form.otherFees = []
        editor.form.items = []
        editor.flags.isCardless = false
        editor.form.itemCost = nil
        let current = OrderEditViewState.makeSample(editor: editor)
        let fields: [OrderEditViewState.FocusedField] = [
            .feeValue(name: "平台手續費"),
            .feeValue(name: "包材費"),
            .itemName(id: "item-1"),
            .itemUnitPrice(id: "item-1"),
            .cardlessDeduction,
            .cardlessSupplement,
            .itemCost,
        ]

        // When
        let cleared = fields.map { current.resolvedFocus(from: previous, current: $0) }

        // Then
        #expect(cleared == Array(repeating: nil, count: fields.count))
    }

    /// 驗證只有數字鍵盤的輸入欄需要完成鍵
    @Test("只有數字欄位需要鍵盤完成鍵")
    func isNumeric_每個輸入欄_只有數字欄位成立() {
        // Given
        let numericFields: [OrderEditViewState.FocusedField] = [
            .chargedAmount,
            .cardlessDeduction,
            .cardlessSupplement,
            .itemCost,
            .foreignDomesticShipping,
            .internationalShipping,
            .domesticShipping,
            .feeValue(name: "平台手續費"),
            .itemUnitPrice(id: "item-1"),
        ]
        let textFields: [OrderEditViewState.FocusedField] = [
            .customerName,
            .itemName(id: "item-1"),
            .notes,
            .newOptionName,
        ]

        // When
        let numericResults = numericFields.map(\.isNumeric)
        let textResults = textFields.map(\.isNumeric)

        // Then
        #expect(numericResults.allSatisfy { $0 })
        #expect(textResults.allSatisfy { !$0 })
    }
}

// MARK: - Private Method

private extension OrderEditViewStateFocusTests {

    /// 建立每一種輸入欄都顯示的無卡訂單
    ///
    /// - Returns: 有一筆商品、兩種來源各一筆費用的表單
    func makeEditor() -> OrderEditEditor {
        var editor = OrderEditEditor.sample
        editor.flags.isCardless = true
        editor.form.sourceFees = [OrderEditFee(name: "平台手續費", calculation: .rate, value: 5)]
        editor.form.otherFees = [OrderEditFee(name: "包材費", calculation: .fixedAmount, value: 30)]
        editor.form.items = [
            OrderEditItem(id: "item-1", name: "面膜", quantity: 1, unitPrice: 100),
        ]
        return editor
    }
}
