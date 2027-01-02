//
//  OrderEditBindingsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Foundation
import SwiftUI
import Testing

@testable import BuyLedger

/// `OrderEditBindings` 的單元測試，涵蓋每個輸入元件寫入後讀回的值與寫到的欄位
///
/// - Note: 狀態沒有出現時以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.hangLimit))
struct OrderEditBindingsTests {

    /// 驗證文字與選單寫入後立即讀回新值，未歸團以空字串表示，改回未歸團時清空開團
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤，表單沒有內容時由 `#require` 丟出
    @Test("文字與選單寫入後立即讀回")
    func bindings_寫入文字與選單_立即讀回新值() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let seed = OrderEditSeed.New(campaignName: nil)
            let handle = await OrderEditTestLedger(environment: environment).openForm(seed)
            let bindings = try makeBindings(of: handle.host)
            let campaignNameBefore = bindings.campaignName.wrappedValue

            // When
            bindings.customerName.wrappedValue = "陳美惠 "
            bindings.notes.wrappedValue = "第一行\n第二行"
            bindings.status.wrappedValue = .purchased
            bindings.paymentReceiptStatus.wrappedValue = .received
            bindings.campaignName.wrappedValue = "四月韓國團"
            let form = handle.host.viewState.editor?.form
            let campaignNameAfter = bindings.campaignName.wrappedValue
            bindings.campaignName.wrappedValue = ""

            // Then
            #expect(campaignNameBefore == "")
            #expect(bindings.customerName.wrappedValue == "陳美惠 ")
            #expect(bindings.notes.wrappedValue == "第一行\n第二行")
            #expect(bindings.status.wrappedValue == .purchased)
            #expect(bindings.paymentReceiptStatus.wrappedValue == .received)
            #expect(campaignNameAfter == "四月韓國團")
            #expect(form?.campaignNames == ["四月韓國團"])
            #expect(handle.host.viewState.editor?.form.campaignNames == [])
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證選擇日期後採用選到的分鐘與目前的秒數
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤，表單沒有內容時由 `#require` 丟出
    /// - Note: 現在時間固定在 1,700,000,000 秒，也就是 20 秒的位置
    @Test("選擇日期後補上目前的秒數")
    func date_選擇另一個日期_採用選到的分鐘() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let seed = OrderEditSeed.New(campaignName: nil)
            let handle = await OrderEditTestLedger(environment: environment).openForm(seed)
            let bindings = try makeBindings(of: handle.host)
            let dateBefore = bindings.date.wrappedValue

            // When
            bindings.date.wrappedValue = Date(timeIntervalSince1970: 1_710_000_000)
            await handle.host.waitUntil { $0.editor?.form.date != dateBefore }

            // Then
            #expect(dateBefore == Date(timeIntervalSince1970: 1_700_000_000))
            #expect(bindings.date.wrappedValue == Date(timeIntervalSince1970: 1_710_000_020))
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證每個金額欄寫入後讀回自己的值，而且寫到同名的欄位
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤，表單或輸入欄不存在時由 `#require` 丟出
    @Test("每個金額欄寫到自己的欄位")
    func number_寫入每個金額欄_只改自己的欄位() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let seed = OrderEditSeed.New(campaignName: nil)
            let handle = await OrderEditTestLedger(environment: environment).openForm(seed)
            let bindings = try makeBindings(of: handle.host)
            let amounts: [(OrderEditViewState.FocusedField, Decimal)] = [
                (.chargedAmount, 1),
                (.cardlessDeduction, Decimal(literal: "2.5")),
                (.cardlessSupplement, 3),
                (.itemCost, 4),
                (.foreignDomesticShipping, 5),
                (.internationalShipping, 6),
                (.domesticShipping, Decimal(literal: "-7.25")),
            ]

            // When
            for (field, amount) in amounts {
                let binding = try #require(bindings.number(for: field))
                binding.wrappedValue = amount
                #expect(binding.wrappedValue == amount)
            }

            // Then
            let form = handle.host.viewState.editor?.form
            #expect(form?.chargedAmount == 1)
            #expect(form?.cardlessDeductionAmount == Decimal(literal: "2.5"))
            #expect(form?.cardlessSupplementAmount == 3)
            #expect(form?.itemCost == 4)
            #expect(form?.foreignDomesticShipping == 5)
            #expect(form?.internationalShipping == 6)
            #expect(form?.domesticShipping == Decimal(literal: "-7.25"))
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證新增的商品可以改名稱、數量與單價，刪除後表單回到沒有修改
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤，商品或輸入欄不存在時由 `#require` 丟出
    @Test("商品的名稱、數量與單價各自寫入")
    func item_新增後逐欄寫入_讀回新值() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let seed = OrderEditSeed.New(campaignName: nil)
            let handle = await OrderEditTestLedger(environment: environment).openForm(seed)
            handle.host.send(Intent.ItemAddRequested.shared)
            await handle.host.waitUntil { $0.editor?.form.items.count == 1 }
            let added = try #require(handle.host.viewState.editor?.form.items.first)
            let bindings = try makeBindings(of: handle.host)
            let quantity = try #require(bindings.quantity(of: added))
            let unitPrice = try #require(bindings.number(for: .itemUnitPrice(id: added.id)))

            // When
            bindings.name(of: added).wrappedValue = "面膜"
            quantity.wrappedValue = 3
            unitPrice.wrappedValue = Decimal(literal: "1234.5")
            let edited = handle.host.viewState.editor?.form.items
            handle.host.send(Intent.ItemsDeleted(itemIds: [added.id]))

            // Then
            let editor = handle.host.viewState.editor
            #expect(added.name == "")
            #expect(added.quantity == 1)
            #expect(added.unitPrice == 0)
            #expect(
                edited == [
                    OrderEditItem(
                        id: added.id,
                        name: "面膜",
                        quantity: 3,
                        unitPrice: Decimal(literal: "1234.5")
                    ),
                ]
            )
            #expect(editor?.form.items == [])
            #expect(editor?.flags.isDirty == false)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證左滑刪除的列位置換成該列商品的識別值，其餘商品順序不變
    ///
    /// - Throws: 建立資料庫、寫入訂單或關閉資料庫失敗時丟出錯誤，表單沒有內容時由 `#require` 丟出
    @Test("刪除中間的商品列只刪除該商品")
    func itemIDs_刪除中間的列_只刪除該商品() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let order = LedgerOrder.fixture(
                id: "A0001",
                items: [(1, "面膜"), (2, "乳液"), (3, "化妝水")].map { id, name in
                    LedgerOrderItem(id: UUID(id), name: name, quantity: 1, unitPrice: 100)
                }
            )
            let ledger = OrderEditTestLedger(environment: environment)
            try await ledger.makeOrderAccess().putOrder(order)
            let seed = OrderEditSeed.Existing(orderId: "A0001")
            let handle = await ledger.openForm(seed)
            let form = try #require(handle.host.viewState.editor?.form)

            // When
            handle.host.send(Intent.ItemsDeleted(itemIds: form.itemIDs(at: IndexSet(integer: 1))))

            // Then
            let names = handle.host.viewState.editor?.form.items.map(\.name)
            #expect(form.itemIDs(at: IndexSet([0, 2])) == [UUID(1), UUID(3)].map(\.uuidString))
            #expect(names == ["面膜", "化妝水"])
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證比例費用以百分比讀寫：寫回同樣的值不算修改，寫入新值才算
    ///
    /// - Throws: 建立資料庫、寫入訂單或關閉資料庫失敗時丟出錯誤，輸入欄不存在時由 `#require` 丟出
    @Test("比例費用以百分比讀寫，寫回同樣的值不算修改")
    func number_比例費用_寫回同樣的值不算修改() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let order = LedgerOrder.fixture(
                id: "A0001",
                categories: ["美妝"],
                feeEntries: [
                    .fixture(
                        name: "平台手續費",
                        value: Decimal(literal: "0.0256"),
                        origin: .orderSource
                    ),
                    .fixture(name: "包材費", calculation: .fixedAmount, value: 30),
                ]
            )
            let ledger = OrderEditTestLedger(environment: environment)
            try await ledger.makeOrderAccess().putOrder(order)
            let seed = OrderEditSeed.Existing(orderId: "A0001")
            let handle = await ledger.openForm(seed)
            let bindings = try makeBindings(of: handle.host)
            let rate = try #require(bindings.number(for: .feeValue(name: "平台手續費")))
            let amount = try #require(bindings.number(for: .feeValue(name: "包材費")))

            // When
            let initialValues = [rate.wrappedValue, amount.wrappedValue]
            rate.wrappedValue = Decimal(literal: "2.56")
            let isDirtyAfterSameValue = handle.host.viewState.editor?.flags.isDirty
            rate.wrappedValue = Decimal(literal: "4.5")
            amount.wrappedValue = 45

            // Then
            let form = handle.host.viewState.editor?.form
            #expect(initialValues == [Decimal(literal: "2.56"), 30])
            #expect(isDirtyAfterSameValue == false)
            #expect([rate.wrappedValue, amount.wrappedValue] == [Decimal(literal: "4.5"), 45])
            #expect(form?.sourceFees.map(\.name) == ["平台手續費"])
            #expect(form?.otherFees.map(\.name) == ["包材費"])
            #expect(handle.host.viewState.editor?.flags.isDirty == true)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證新增選項頁的名稱與付款方式分類寫入後立即讀回，沒有新增中的選項時是空值
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤，表單沒有內容時由 `#require` 丟出
    @Test("新增選項頁的名稱與分類寫入後立即讀回")
    func addOption_寫入名稱與分類_立即讀回() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let seed = OrderEditSeed.New(campaignName: nil)
            let handle = await OrderEditTestLedger(environment: environment).openForm(seed)
            let bindings = try makeBindings(of: handle.host)
            let nameBefore = bindings.addOptionName.wrappedValue
            let flagsBefore = [
                bindings.addOptionIsCardless.wrappedValue,
                bindings.addOptionIsBankTransfer.wrappedValue,
            ]
            handle.host.send(Intent.AddOptionTapped(kind: .PAYMENT_METHOD))

            // When
            bindings.addOptionName.wrappedValue = "無卡分期"
            bindings.addOptionIsCardless.wrappedValue = true
            bindings.addOptionIsBankTransfer.wrappedValue = true

            // Then
            let addOption = handle.host.viewState.addOption
            #expect(nameBefore == "")
            #expect(flagsBefore == [false, false])
            #expect(bindings.addOptionName.wrappedValue == "無卡分期")
            #expect(bindings.addOptionIsCardless.wrappedValue)
            #expect(bindings.addOptionIsBankTransfer.wrappedValue)
            #expect(
                addOption == OrderEditAddOption(
                    kind: .paymentMethod,
                    name: "無卡分期",
                    isCardless: true,
                    isBankTransfer: true,
                    canSubmit: true,
                    hasFailed: false
                )
            )
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證名稱欄的焦點綁定讀寫宿主的焦點，取消聚焦時不清掉別欄的焦點
    @Test("名稱欄的焦點綁定讀寫宿主的焦點")
    func isAddOptionNameFocused_寫入_只改名稱欄的焦點() {
        // Given
        let editor = OrderEditEditor.sample
        let host = OrderEditStoreFactory.Handle(fixed: .makeSample(editor: editor)).host
        let binding = OrderEditBindings(host: host, editor: editor).isAddOptionNameFocused

        // When
        binding.wrappedValue = true
        let focused = host.focusedField
        binding.wrappedValue = false
        let released = host.focusedField
        host.focusedField = .notes
        binding.wrappedValue = false

        // Then
        #expect(focused == .newOptionName)
        #expect(released == nil)
        #expect(host.focusedField == .notes)
        #expect(!binding.wrappedValue)
    }

    /// 驗證文字欄、已移除的項目與讀不懂的數值都不提供數字綁定，商品數量讀不懂時也不提供
    @Test("不能以數字編輯的欄位不提供綁定")
    func number_不是數字或讀不懂_沒有綁定() {
        // Given
        var editor = OrderEditEditor.sample
        editor.form.itemCost = nil
        let unreadableItem = OrderEditItem(id: "item-1", name: "面膜", quantity: nil, unitPrice: nil)
        editor.form.items = [unreadableItem]
        let bindings = OrderEditBindings(
            host: OrderEditStoreFactory.Handle(fixed: .makeSample(editor: editor)).host,
            editor: editor
        )
        let fields: [OrderEditViewState.FocusedField] = [
            .customerName,
            .notes,
            .itemName(id: "item-1"),
            .itemCost,
            .itemUnitPrice(id: "item-1"),
            .itemUnitPrice(id: "已移除"),
            .feeValue(name: "已移除"),
        ]

        // When
        let availableFields = fields.filter { bindings.number(for: $0) != nil }

        // Then
        #expect(availableFields == [])
        #expect(bindings.quantity(of: unreadableItem) == nil)
    }

    /// 驗證宿主已經沒有表單內容時，畫面關閉動畫期間讀到的仍是關閉前的值
    ///
    /// - Throws: 輸入欄不存在時由 `#require` 丟出
    @Test("宿主沒有內容時沿用畫面最後的值")
    func bindings_宿主沒有內容_沿用最後的值() throws {
        // Given
        var editor = OrderEditEditor.sample
        editor.form.customerName = "陳美惠"
        editor.form.chargedAmount = 1_200
        let item = OrderEditItem(id: "item-1", name: "面膜", quantity: 2, unitPrice: 100)
        editor.form.items = [item]
        let bindings = OrderEditBindings(
            host: OrderEditStoreFactory.Handle(
                fixed: .makeSample(phase: .closed, editor: nil)
            ).host,
            editor: editor
        )

        // When
        let chargedAmount = try #require(bindings.number(for: .chargedAmount))
        let quantity = try #require(bindings.quantity(of: item))

        // Then
        #expect(bindings.customerName.wrappedValue == "陳美惠")
        #expect(chargedAmount.wrappedValue == 1_200)
        #expect(bindings.name(of: item).wrappedValue == "面膜")
        #expect(quantity.wrappedValue == 2)
    }
}

// MARK: - Nested Types

private extension OrderEditBindingsTests {

    /// 送給共用 Store 的意圖
    typealias Intent = SharedPresentation.orderedit.OrderEditIntent

    /// 開啟表單的方式
    typealias OrderEditSeed = SharedPresentation.orderedit.OrderEditSeed
}

// MARK: - Private Method

private extension OrderEditBindingsTests {

    /// 以目前顯示的內容建立綁定
    ///
    /// - Parameter host: 可以編輯的表單
    /// - Returns: 讀寫這個表單的綁定
    /// - Throws: 表單沒有內容時由 `#require` 丟出
    func makeBindings(of host: OrderEditStoreFactory.Host) throws -> OrderEditBindings {
        OrderEditBindings(host: host, editor: try #require(host.viewState.editor))
    }
}
