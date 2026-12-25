//
//  OrderEditStoreBridgeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Foundation
import KotlinCoroutineSupport
import Testing

@testable import BuyLedger

/// Swift 端經外觀類別使用訂單表單共用 Store 的單元測試
///
/// - Note: 狀態沒有送出時串流不會結束，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct OrderEditStoreBridgeTests {

    // MARK: - Properties

    /// 收下讀不懂的欄位紀錄
    private let faults = EventLog()

    /// 測試使用的數值讀取器，紀錄寫進 `faults`
    private let reader: SharedFieldReader

    // MARK: - Init

    /// 建立把紀錄寫進 `faults` 的讀取器
    init() {
        let faults = faults
        reader = SharedFieldReader(screenName: "訂單編輯表單", record: { faults.append($0) })
    }

    /// 驗證開啟既有訂單時先讀取，讀好後每個欄位都是資料庫的內容，金額、日期與明細沒有經過轉換誤差
    ///
    /// - Throws: 建立資料庫、寫入訂單或讀取串流失敗時丟出錯誤
    @Test("開啟既有訂單時逐欄帶入資料庫的內容")
    func makeOrderEditStore_編輯既有訂單_逐欄帶入內容() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await OrderEditStoreTestSupport.makeOrderService(environment)
                .createOrder(fullOrder)

            // When
            let facade = environment.object.makeOrderEditStore(
                seed: OrderEditSeed.Existing(orderId: "A0001")
            )
            let initial = OrderEditViewState(facade.currentState(), reader: reader)
            let opened = try await firstViewState(of: facade) { $0.phase == .editing }
            facade.close()

            // Then
            let editor = try #require(opened.editor)
            #expect(initial.phase == .loading)
            #expect(initial.editor == nil)
            #expect(!opened.isNewOrder)
            #expect(editor.originalDisplayID == "A0001")
            #expect(editor.form == fullForm(itemIDs: editor.form.items.map(\.id)))
            #expect(editor.form.items.count == 1)
            #expect(faults.events.isEmpty)
        }
    }

    // spectra-scenario: order-editor-options / An unconfigured combination on an existing order is shown as stored
    /// 驗證既有訂單的訂單來源 IG 不接受它的付款方式信用卡時，照存檔內容顯示信用卡與原有費用，不算修改而且可以儲存
    ///
    /// - Throws: 建立資料庫、寫入主檔與訂單或讀取串流失敗時丟出錯誤
    @Test("既有訂單的組合沒有設定時照原樣顯示")
    func makeOrderEditStore_既有訂單的組合沒有設定_付款方式與費用照原樣() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let lookupService = SharedLookupTestAccess(environment: environment).service
            _ = try await lookupService.addItem(
                .orderSource,
                LookupItemAddition(name: "IG", flags: .none)
            )
            _ = try await lookupService.addAcceptedPaymentMethod(
                "IG",
                LookupItemAddition(name: "銀行轉帳", flags: .none)
            )
            try await OrderEditStoreTestSupport.makeOrderService(environment)
                .createOrder(fullOrder)
            let facade = environment.object.makeOrderEditStore(
                seed: OrderEditSeed.Existing(orderId: "A0001")
            )

            // When
            let opened = try await firstViewState(of: facade) { $0.phase == .editing }
            facade.close()

            // Then
            let editor = try #require(opened.editor)
            #expect(editor.form.paymentMethod == "信用卡")
            #expect(
                editor.form.sourceFees == [
                    OrderEditFee(name: "平台手續費", calculation: .rate, value: 3),
                ]
            )
            #expect(
                editor.form.otherFees == [
                    OrderEditFee(name: "包材費", calculation: .fixedAmount, value: 30),
                ]
            )
            #expect(!editor.flags.isDirty)
            #expect(editor.flags.canSave)
            #expect(faults.events.isEmpty)
        }
    }

    /// 驗證逐欄送出意圖後，狀態在送出當下就是新值，儲存後從輸出串流得知，資料庫有同樣內容的訂單
    ///
    /// - Throws: 建立資料庫、讀取訂單或讀取串流失敗時丟出錯誤，沒有新增訂單時由 `#require` 丟出
    @Test("新增表單逐欄輸入後儲存，資料庫有同樣內容的訂單")
    func send_逐欄輸入後儲存_寫入同樣內容() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makeOrderEditStore(
                seed: OrderEditSeed.New(campaignName: nil)
            )
            _ = try await firstViewState(of: facade) { $0.phase == .editing }
            facade.send(intent: Intent.CustomerNameChanged(name: "陳美惠"))
            facade.send(intent: Intent.OrderSourceSelected(name: "IG"))
            facade.send(intent: Intent.CategorySelected(name: "美妝"))
            facade.send(
                intent: Intent.StatusSelected(status: OrderStatus.confirmed.sharedOrderStatus)
            )
            facade.send(intent: Intent.AmountChanged(field: .CHARGED_AMOUNT, text: "1234.5"))
            facade.send(intent: Intent.NotesChanged(notes: "備註"))
            let edited = OrderEditViewState(facade.currentState(), reader: reader)

            // When
            facade.send(intent: Intent.SaveTapped.shared)
            for try await count in facade.outputSequence.asAsyncSequence() where count > 0 {
                break
            }
            let outputs = facade.takeOutputs().map { OrderEditViewOutput($0) }
            facade.close()

            // Then
            let orders = try await OrderEditStoreTestSupport.makeOrderService(environment)
                .fetchOrders()
            let order = try #require(orders.first)
            #expect(edited.isNewOrder)
            #expect(edited.canSave)
            #expect(edited.editor?.form.chargedAmount == .literal("1234.5"))
            #expect(outputs == [.orderCreated(orderID: order.id)])
            #expect(orders.count == 1)
            #expect(order.customer.name == "陳美惠")
            #expect(order.orderSource == "IG")
            #expect(order.categories == ["美妝"])
            #expect(order.status == .confirmed)
            #expect(order.chargedAmount == .literal("1234.5"))
            #expect(order.notes == "備註")
            #expect(faults.events.isEmpty)
        }
    }

    // spectra-scenario: shared-presentation-store / Leading and trailing spaces
    /// 驗證輸入的頭尾空白原樣留在 Store，輸入元件讀回同樣的文字
    ///
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤
    @Test("備註頭尾的空白原樣保留")
    func send_頭尾有空白的文字_原樣保留() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makeOrderEditStore(
                seed: OrderEditSeed.New(campaignName: nil)
            )
            _ = try await firstViewState(of: facade) { $0.phase == .editing }

            // When
            facade.send(intent: Intent.NotesChanged(notes: " abc "))
            let storedNotes = facade.currentState().content.editor?.form.notes
            let viewState = OrderEditViewState(facade.currentState(), reader: reader)
            facade.close()

            // Then
            #expect(storedNotes == " abc ")
            #expect(viewState.editor?.form.notes == " abc ")
        }
    }

    // spectra-scenario: shared-presentation-store / Typing a decimal separator
    /// 驗證金額欄直接輸入「12.」時 Store 保存 12，接著輸入「12.5」時保存 12.5，文字都是使用者輸入的樣子
    ///
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤，表單沒有內容時由 `#require` 丟出
    @Test("金額欄輸入小數點後再輸入數字，依序保存 12 與 12.5")
    func send_輸入小數點再輸入數字_依序保存數值() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makeOrderEditStore(
                seed: OrderEditSeed.New(campaignName: nil)
            )
            _ = try await firstViewState(of: facade) { $0.phase == .editing }

            // When
            let amounts = try ["12.", "12.5"].map { text in
                facade.send(intent: Intent.AmountChanged(field: .CHARGED_AMOUNT, text: text))
                return try #require(facade.currentState().content.editor).form.chargedAmount
            }
            let viewState = OrderEditViewState(facade.currentState(), reader: reader)
            facade.close()

            // Then
            #expect(amounts.map(\.text) == ["12.", "12.5"])
            #expect(amounts.map(\.value) == ["12", "12.5"])
            #expect(viewState.editor?.form.chargedAmount == .literal("12.5"))
        }
    }

    /// 驗證草稿可以轉成文字，以草稿重新開啟表單時保留還沒儲存的輸入
    ///
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤，沒有草稿時由 `#require` 丟出
    @Test("以草稿重新開啟表單時保留還沒儲存的輸入")
    func makeOrderEditStore_以草稿開啟_保留輸入的內容() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makeOrderEditStore(
                seed: OrderEditSeed.New(campaignName: nil)
            )
            _ = try await firstViewState(of: facade) { $0.phase == .editing }
            facade.send(intent: Intent.CustomerNameChanged(name: "陳美惠"))
            let draft = try #require(facade.currentState().draft)
            facade.close()

            // When
            let text = draft.encoded()
            let restored = environment.object.makeOrderEditStore(
                seed: OrderEditSeed.Restored(draft: draft)
            )
            let viewState = try await firstViewState(of: restored) { $0.phase == .editing }
            restored.close()

            // Then
            #expect(text.contains("陳美惠"))
            #expect(viewState.editor?.form.customerName == "陳美惠")
        }
    }

    /// 驗證關閉後丟棄還沒取走的輸出，再送出意圖不改變輸入內容
    ///
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤
    @Test("關閉後沒有輸出而且送出意圖沒有作用")
    func close_有還沒取走的輸出_關閉後沒有輸出() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makeOrderEditStore(
                seed: OrderEditSeed.New(campaignName: nil)
            )
            _ = try await firstViewState(of: facade) { $0.phase == .editing }
            facade.send(intent: Intent.CancelTapped.shared)
            let closed = OrderEditViewState(facade.currentState(), reader: reader)

            // When
            facade.close()
            facade.send(intent: Intent.CustomerNameChanged(name: "關閉後的名稱"))
            let outputs = facade.takeOutputs().map { OrderEditViewOutput($0) }
            facade.close()

            // Then
            #expect(closed.phase == .closed)
            #expect(outputs == [])
            #expect(OrderEditViewState(facade.currentState(), reader: reader) == closed)
        }
    }
}

// MARK: - Nested Types

private extension OrderEditStoreBridgeTests {

    /// 送給訂單表單共用 Store 的意圖
    typealias Intent = SharedPresentation.orderedit.OrderEditIntent

    /// 開啟表單的方式
    typealias OrderEditSeed = SharedPresentation.orderedit.OrderEditSeed
}

// MARK: - Computed Properties

private extension OrderEditStoreBridgeTests {

    /// 每個欄位都有內容的訂單 `A0001`，來源為 IG、付款方式為信用卡
    var fullOrder: LedgerOrder {
        .fixture(
            id: "A0001",
            customer: LedgerCustomer(name: "陳美惠", initials: "MH", tier: .regular),
            status: .shipping,
            currency: .krw,
            date: Date(timeIntervalSince1970: 1_776_211_200),
            items: [LedgerOrderItem(id: UUID(1), name: "香水", quantity: 2, unitPrice: 95_000)],
            itemCost: .literal("8892.55"),
            domesticShipping: 80,
            internationalShipping: .literal("320.5"),
            foreignDomesticShipping: 10,
            chargedAmount: 11_800,
            orderSource: "IG",
            categories: ["美妝", "服飾"],
            paymentMethod: "信用卡",
            notes: "第一行\n第二行",
            campaignNames: ["四月韓國團"],
            paymentReceiptStatus: .received,
            feeEntries: [
                .fixture(
                    name: "平台手續費",
                    rounding: .roundUp,
                    value: .literal("0.03"),
                    origin: .orderSource
                ),
                .fixture(name: "包材費", calculation: .fixedAmount, value: 30),
            ]
        )
    }
}

// MARK: - Private Method

private extension OrderEditStoreBridgeTests {

    /// 開啟 `fullOrder` 後表單應有的內容，比例費用的數值是百分比
    ///
    /// - Parameter itemIDs: 商品明細在表單裡的識別碼，由共用模組產生
    /// - Returns: 表單內容
    func fullForm(itemIDs: [String]) -> OrderEditForm {
        OrderEditForm(
            customerName: "陳美惠",
            orderSource: "IG",
            categories: ["美妝", "服飾"],
            status: .shipping,
            currencyCode: "KRW",
            date: Date(timeIntervalSince1970: 1_776_211_200),
            paymentMethod: "信用卡",
            reconciliationStatus: "",
            campaignNames: ["四月韓國團"],
            paymentReceiptStatus: .received,
            itemCost: .literal("8892.55"),
            domesticShipping: 80,
            internationalShipping: .literal("320.5"),
            foreignDomesticShipping: 10,
            chargedAmount: 11_800,
            cardlessDeductionAmount: 0,
            cardlessSupplementAmount: 0,
            items: itemIDs.map {
                OrderEditItem(id: $0, name: "香水", quantity: 2, unitPrice: 95_000)
            },
            sourceFees: [OrderEditFee(name: "平台手續費", calculation: .rate, value: 3)],
            otherFees: [OrderEditFee(name: "包材費", calculation: .fixedAmount, value: 30)],
            notes: "第一行\n第二行"
        )
    }

    /// 等到狀態符合條件
    ///
    /// - Parameters:
    ///   - facade: 訂單表單的共用 Store
    ///   - condition: 要等的條件
    /// - Returns: 第一個符合條件的畫面值；串流提前結束時是目前的畫面值
    /// - Throws: 讀取串流失敗時丟出錯誤
    func firstViewState(
        of facade: SharedPresentation.orderedit.OrderEditStoreFacade,
        where condition: (_ viewState: OrderEditViewState) -> Bool
    ) async throws -> OrderEditViewState {
        for try await state in facade.state.asAsyncSequence() {
            let viewState = OrderEditViewState(state, reader: reader)
            if condition(viewState) {
                return viewState
            }
        }
        return OrderEditViewState(facade.currentState(), reader: reader)
    }
}
