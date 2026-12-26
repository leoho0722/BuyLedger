//
//  OrderSourceManagementStoreBridgeTests.swift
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

/// Swift 端經外觀類別使用訂單來源管理頁共用 Store 的單元測試
///
/// - Note: 狀態沒有送出時串流不會結束，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct OrderSourceManagementStoreBridgeTests {

    // MARK: - Properties

    /// 收下讀不懂的欄位紀錄
    private let faults = EventLog()

    /// 測試使用的數值讀取器，紀錄寫進 `faults`
    private let reader: SharedFieldReader

    // MARK: - Init

    /// 建立把紀錄寫進 `faults` 的讀取器
    init() {
        let faults = faults
        reader = SharedFieldReader(screenName: "訂單來源管理頁", record: { faults.append($0) })
    }

    // spectra-scenario: lookup-management / Add a lookup item
    /// 驗證在新增表單輸入名稱後儲存，表單關閉而且清單出現新的訂單來源
    ///
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤
    @Test("新增訂單來源後表單關閉，清單出現新名稱")
    func makeOrderSourceManagementStore_新增訂單來源_寫入後關閉表單() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makeOrderSourceManagementStore()
            facade.send(intent: OrderSourceManagementIntent.AddButtonTapped.shared)
            let opened = OrderSourceManagementViewState(facade.currentState(), reader: reader)
            facade.send(intent: OrderSourceManagementIntent.NameChanged(name: "賣貨便"))
            let edited = OrderSourceManagementViewState(facade.currentState(), reader: reader)

            // When
            facade.send(intent: OrderSourceManagementIntent.SaveButtonTapped.shared)
            let saved = try await firstViewState(of: facade) {
                $0.form == nil && !$0.names.isEmpty
            }
            facade.close()

            // Then
            let catalog = await SharedLookupTestAccess(environment: environment).service.fetchCatalog()
            #expect(opened.form == .addition(.makeSample()))
            #expect(
                edited.form == .addition(
                    .makeSample(name: "賣貨便", canSubmit: true, hasUnsavedChanges: true)
                )
            )
            #expect(saved.names == ["賣貨便"])
            #expect(catalog.catalog.orderSourceInfos == [.fixture(name: "賣貨便")])
        }
    }

    // spectra-scenario: lookup-management / Configure a platform fee and an accepted payment method
    /// 驗證加入自身費用與接受的付款方式後儲存，百分比存成小數，表單關閉
    ///
    /// - Throws: 建立資料庫、寫入主檔或讀取串流失敗時丟出錯誤
    @Test("設定平台費用與接受的付款方式後，資料庫存成小數")
    func send_設定費用與付款方式_寫入後關閉表單() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let service = SharedLookupTestAccess(environment: environment).service
            try await seedCatalog(service)
            let facade = environment.object.makeOrderSourceManagementStore()
            facade.send(intent: OrderSourceManagementIntent.EditButtonTapped(name: "蝦皮"))
            _ = try await firstViewState(of: facade) { $0.form != nil }
            facade.send(intent: OrderSourceManagementIntent.FeeAddTapped.shared)
            let added = OrderSourceManagementViewState(facade.currentState(), reader: reader)
            let sourceFee = try #require(added.form?.editing?.fees.first)
            facade.send(
                intent: OrderSourceManagementIntent.FeeItemSelected(
                    previous: sourceFee.feeItemName,
                    selected: "平台手續費"
                )
            )
            facade.send(
                intent: OrderSourceManagementIntent.FeeValueChanged(
                    feeItemName: "平台手續費",
                    value: "5"
                )
            )
            facade.send(intent: OrderSourceManagementIntent.PaymentMethodAddTapped.shared)
            facade.send(
                intent: OrderSourceManagementIntent.PaymentFeeAddTapped(paymentMethodName: "信用卡")
            )
            facade.send(
                intent: OrderSourceManagementIntent.PaymentFeeValueChanged(
                    paymentMethodName: "信用卡",
                    feeItemName: "金流手續費",
                    value: "2.5"
                )
            )
            let edited = OrderSourceManagementViewState(facade.currentState(), reader: reader)

            // When
            facade.send(intent: OrderSourceManagementIntent.SaveButtonTapped.shared)
            _ = try await firstViewState(of: facade) { $0.form == nil }
            facade.close()

            // Then
            let catalog = await service.fetchCatalog()
            #expect(edited.form?.editing?.feeValue(of: "平台手續費") == 5)
            #expect(
                edited.form?.editing?.paymentFeeValue(of: "金流手續費", under: "信用卡")
                    == .literal("2.5")
            )
            #expect(edited.form?.editing?.canAddFee == false)
            #expect(edited.form?.editing?.canAddAcceptedPaymentMethod == false)
            #expect(edited.form?.editing?.hasUnsavedChanges == true)
            #expect(
                catalog.catalog.orderSourceInfos == [
                    .fixture(
                        name: "蝦皮",
                        fees: [FeeItemValue(feeItemName: "平台手續費", value: .literal("0.05"))],
                        acceptedPaymentMethods: [
                            AcceptedPaymentMethod(
                                paymentMethodName: "信用卡",
                                fees: [
                                    FeeItemValue(
                                        feeItemName: "金流手續費",
                                        value: .literal("0.025")
                                    ),
                                ]
                            ),
                        ]
                    ),
                ]
            )
            #expect(faults.events == [])
        }
    }

    // spectra-scenario: lookup-management / Each accepted payment method carries its own value of the same fee item
    /// 驗證開啟編輯表單時逐欄帶入既有設定，兩個付款方式各自保留同一費用項目的數值，列接著編號
    ///
    /// - Throws: 建立資料庫、寫入主檔或讀取串流失敗時丟出錯誤
    @Test("編輯表單逐欄帶入設定，付款方式各自保留數值")
    func send_編輯既有訂單來源_表單逐欄帶入設定() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let service = SharedLookupTestAccess(environment: environment).service
            try await seedCatalog(service)
            _ = try await service.addItem(
                .paymentMethod,
                LookupItemAddition(name: "銀行轉帳", flags: .none)
            )
            _ = try await service.updateOrderSource(
                "蝦皮",
                .fixture(
                    name: "蝦皮",
                    fees: [FeeItemValue(feeItemName: "平台手續費", value: .literal("0.05"))],
                    acceptedPaymentMethods: [
                        AcceptedPaymentMethod(
                            paymentMethodName: "信用卡",
                            fees: [
                                FeeItemValue(feeItemName: "金流手續費", value: .literal("0.02")),
                            ]
                        ),
                        AcceptedPaymentMethod(
                            paymentMethodName: "銀行轉帳",
                            fees: [
                                FeeItemValue(feeItemName: "金流手續費", value: .literal("0.01")),
                            ]
                        ),
                    ]
                ),
                .refuse
            )
            let facade = environment.object.makeOrderSourceManagementStore()

            // When
            facade.send(intent: OrderSourceManagementIntent.EditButtonTapped(name: "蝦皮"))
            let opened = try await firstViewState(of: facade) { $0.form != nil }
            facade.close()

            // Then
            let form = try #require(opened.form?.editing)
            #expect(form.originalName == "蝦皮")
            #expect(form.name == "蝦皮")
            #expect(
                form.fees == [
                    OrderSourceFeeRow(
                        index: 0,
                        feeItemName: "平台手續費",
                        value: 5,
                        options: ["平台手續費"]
                    ),
                ]
            )
            #expect(
                form.acceptedPaymentMethods.map(\.paymentMethodName) == ["信用卡", "銀行轉帳"]
            )
            #expect(form.acceptedPaymentMethods.map(\.index) == [0, 1])
            #expect(form.acceptedPaymentMethods.map(\.canAddFee) == [false, false])
            #expect(
                form.acceptedPaymentMethods.map(\.fees) == [
                    [
                        OrderSourceFeeRow(
                            index: 0,
                            feeItemName: "金流手續費",
                            value: 2,
                            options: ["金流手續費"]
                        ),
                    ],
                    [
                        OrderSourceFeeRow(
                            index: 1,
                            feeItemName: "金流手續費",
                            value: 1,
                            options: ["金流手續費"]
                        ),
                    ],
                ]
            )
            #expect(form.canAddFee == false)
            #expect(form.canAddAcceptedPaymentMethod == false)
            #expect(form.canSubmit)
            #expect(form.hasUnsavedChanges == false)
            #expect(form.rejection == nil)
            #expect(form.problem == nil)
            #expect(faults.events == [])
        }
    }

    /// 驗證改成既有名稱時先詢問合併，確認後兩筆合併成一筆
    ///
    /// - Throws: 建立資料庫、寫入主檔或讀取串流失敗時丟出錯誤
    @Test("改成既有名稱時先詢問，確認後合併成一筆")
    func send_改成既有名稱_詢問後合併() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let service = SharedLookupTestAccess(environment: environment).service
            for name in ["蝦皮", "賣貨便"] {
                _ = try await service.addItem(
                    .orderSource,
                    LookupItemAddition(name: name, flags: .none)
                )
            }
            let facade = environment.object.makeOrderSourceManagementStore()
            facade.send(intent: OrderSourceManagementIntent.EditButtonTapped(name: "賣貨便"))
            _ = try await firstViewState(of: facade) { $0.form != nil }
            facade.send(intent: OrderSourceManagementIntent.NameChanged(name: "蝦皮"))

            // When
            facade.send(intent: OrderSourceManagementIntent.SaveButtonTapped.shared)
            let asking = OrderSourceManagementViewState(facade.currentState(), reader: reader)
            facade.send(intent: OrderSourceManagementIntent.MergeConfirmed.shared)
            let merged = try await firstViewState(of: facade) {
                $0.form == nil && $0.names.count == 1
            }
            facade.close()

            // Then
            #expect(asking.form?.editing?.isMergeConfirmationPresented == true)
            #expect(asking.form?.editing?.isSaving == false)
            #expect(merged.names == ["蝦皮"])
        }
    }

    // spectra-scenario: shared-presentation-store / The record was removed
    /// 驗證項目在別處刪除後存檔時表單留著並標示原因，只能關閉
    ///
    /// - Throws: 建立資料庫、寫入主檔或讀取串流失敗時丟出錯誤
    @Test("別處刪除後存檔時標示原因，不能再送出")
    func send_別處已刪除_標示原因且不能送出() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let service = SharedLookupTestAccess(environment: environment).service
            try await seedCatalog(service)
            let facade = environment.object.makeOrderSourceManagementStore()
            facade.send(intent: OrderSourceManagementIntent.EditButtonTapped(name: "蝦皮"))
            _ = try await firstViewState(of: facade) { $0.form != nil }
            _ = try await service.removeItem(.orderSource, "蝦皮")
            facade.send(intent: OrderSourceManagementIntent.NameChanged(name: "賣貨便"))

            // When
            facade.send(intent: OrderSourceManagementIntent.SaveButtonTapped.shared)
            let conflicted = try await firstViewState(of: facade) {
                $0.form?.editing?.problem != nil
            }
            facade.close()

            // Then
            #expect(conflicted.form?.editing?.problem == .removedElsewhere)
            #expect(conflicted.form?.editing?.name == "賣貨便")
            #expect(conflicted.form?.editing?.canSubmit == false)
        }
    }

    /// 驗證這一頁不會送出輸出，關閉後再送出意圖不改變狀態
    ///
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤
    @Test("沒有輸出，關閉後送出意圖沒有作用")
    func close_關閉後_沒有輸出而且送出意圖沒有作用() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makeOrderSourceManagementStore()
            var outputCount: Int64?
            facade.send(intent: OrderSourceManagementIntent.AddButtonTapped.shared)
            facade.send(intent: OrderSourceManagementIntent.NameChanged(name: "關閉前"))
            for try await count in facade.outputSequence.asAsyncSequence() {
                outputCount = count
                break
            }

            // When
            facade.close()
            facade.send(intent: OrderSourceManagementIntent.NameChanged(name: "關閉後"))
            facade.close()

            // Then
            let viewState = OrderSourceManagementViewState(facade.currentState(), reader: reader)
            #expect(outputCount == 0)
            #expect(facade.takeOutputs().isEmpty)
            #expect(viewState.form?.addition?.name == "關閉前")
        }
    }
}

// MARK: - Nested Types

private extension OrderSourceManagementStoreBridgeTests {

    /// 送給共用 Store 的意圖
    typealias OrderSourceManagementIntent
        = SharedPresentation.lookups.ordersources.OrderSourceManagementIntent
}

// MARK: - Private Method

private extension OrderSourceManagementStoreBridgeTests {

    /// 寫入一個訂單來源、一個付款方式與兩個比例費用項目
    ///
    /// - Parameter service: 主檔的寫入
    /// - Throws: 寫入失敗時丟出錯誤
    func seedCatalog(_ service: LookupService) async throws {
        _ = try await service.addItem(
            .orderSource,
            LookupItemAddition(name: "蝦皮", flags: .none)
        )
        _ = try await service.addItem(
            .paymentMethod,
            LookupItemAddition(name: "信用卡", flags: .none)
        )
        for name in ["平台手續費", "金流手續費"] {
            _ = try await service.addFeeItem(.fixture(name: name, calculation: .rate))
        }
    }

    /// 等到狀態符合條件
    ///
    /// - Parameters:
    ///   - facade: 訂單來源管理頁的共用 Store
    ///   - condition: 要等的條件
    /// - Returns: 第一個符合條件的畫面值；串流提前結束時是目前的畫面值
    /// - Throws: 讀取串流失敗時丟出錯誤
    func firstViewState(
        of facade: SharedPresentation.lookups.ordersources.OrderSourceManagementStoreFacade,
        where condition: (_ viewState: OrderSourceManagementViewState) -> Bool
    ) async throws -> OrderSourceManagementViewState {
        for try await state in facade.state.asAsyncSequence() {
            let viewState = OrderSourceManagementViewState(state, reader: reader)
            if condition(viewState) {
                return viewState
            }
        }
        return OrderSourceManagementViewState(facade.currentState(), reader: reader)
    }
}
