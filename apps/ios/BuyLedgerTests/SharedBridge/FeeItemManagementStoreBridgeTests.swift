//
//  FeeItemManagementStoreBridgeTests.swift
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

/// Swift 端經外觀類別使用費用項目管理頁共用 Store 的單元測試
///
/// - Note: 狀態沒有送出時串流不會結束，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct FeeItemManagementStoreBridgeTests {

    // MARK: - Properties

    /// 收下讀不懂的欄位紀錄
    private let faults = EventLog()

    /// 測試使用的數值讀取器，紀錄寫進 `faults`
    private let reader: SharedFieldReader

    // MARK: - Init

    /// 建立把紀錄寫進 `faults` 的讀取器
    init() {
        let faults = faults
        reader = SharedFieldReader(screenName: "費用項目管理頁", record: { faults.append($0) })
    }

    // spectra-scenario: lookup-management / Add a fee item
    /// 驗證在新增表單輸入比例後儲存，百分比存成小數，表單關閉而且清單出現新項目
    ///
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤
    @Test("新增比例費用後表單關閉，清單與資料庫都是小數")
    func makeFeeItemManagementStore_新增比例費用_寫入後關閉表單() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makeFeeItemManagementStore()
            facade.send(intent: FeeItemManagementIntent.AddButtonTapped.shared)
            let opened = FeeItemManagementViewState(facade.currentState(), reader: reader)
            facade.send(intent: FeeItemManagementIntent.NameChanged(name: "平台手續費"))
            facade.send(
                intent: FeeItemManagementIntent.CalculationSelected(
                    calculation: FeeCalculation.rate.sharedFeeCalculation
                )
            )
            facade.send(intent: FeeItemManagementIntent.ValueChanged(value: "5"))
            let edited = FeeItemManagementViewState(facade.currentState(), reader: reader)

            // When
            facade.send(intent: FeeItemManagementIntent.SaveButtonTapped.shared)
            let saved = try await firstViewState(of: facade) {
                $0.form == nil && !$0.items.isEmpty
            }
            facade.close()

            // Then
            let catalog = await SharedLookupTestAccess(environment: environment).service.fetchCatalog()
            #expect(opened.form == .makeSample())
            #expect(edited.form?.showsRateBase == true)
            #expect(edited.form?.value == 5)
            #expect(edited.form?.hasUnsavedChanges == true)
            #expect(
                saved.items == [
                    FeeItemListRow(
                        name: "平台手續費",
                        calculation: .rate,
                        defaultValue: .literal("0.05")
                    ),
                ]
            )
            #expect(catalog.catalog.feeItems.map(\.name) == ["平台手續費"])
            #expect(catalog.catalog.feeItems.map(\.defaultValue) == [.literal("0.05")])
            #expect(faults.events == [])
        }
    }

    /// 驗證開啟編輯表單時逐欄帶入既有設定，三個選項對映成 App 的型別，比例以百分比顯示
    ///
    /// - Throws: 建立資料庫、寫入主檔或讀取串流失敗時丟出錯誤
    @Test("編輯表單逐欄帶入既有設定，比例以百分比顯示")
    func send_編輯既有費用項目_表單逐欄帶入設定() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            _ = try await SharedLookupTestAccess(environment: environment).service.addFeeItem(
                .fixture(
                    name: "金流手續費",
                    calculation: .rate,
                    rateBase: .foreignCardPayment,
                    rounding: .roundUp,
                    defaultValue: .literal("0.02"),
                    appliesToNewOrders: true
                )
            )
            let facade = environment.object.makeFeeItemManagementStore()

            // When
            facade.send(intent: FeeItemManagementIntent.EditButtonTapped(name: "金流手續費"))
            let opened = try await firstViewState(of: facade) { $0.form != nil }
            facade.close()

            // Then
            #expect(
                opened.form == FeeItemEditForm(
                    originalName: "金流手續費",
                    name: "金流手續費",
                    calculation: .rate,
                    rateBase: .foreignCardPayment,
                    showsRateBase: true,
                    rounding: .roundUp,
                    value: 2,
                    appliesToNewOrders: true,
                    canSubmit: true,
                    isSaving: false,
                    hasUnsavedChanges: false,
                    isDiscardConfirmationPresented: false,
                    isMergeConfirmationPresented: false,
                    rejection: nil,
                    problem: nil
                )
            )
            #expect(faults.events == [])
        }
    }

    // spectra-scenario: lookup-management / Invalid values keep the editor open
    /// 驗證比例超過百分之百時表單留著並帶出原因，修改數值後原因消失
    ///
    /// - Throws: 建立資料庫失敗時丟出錯誤
    @Test("比例超過百分之百時表單留著並顯示原因")
    func send_比例超過百分之百_留在表單顯示原因() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makeFeeItemManagementStore()
            facade.send(intent: FeeItemManagementIntent.AddButtonTapped.shared)
            facade.send(intent: FeeItemManagementIntent.NameChanged(name: "平台手續費"))
            facade.send(
                intent: FeeItemManagementIntent.CalculationSelected(
                    calculation: FeeCalculation.rate.sharedFeeCalculation
                )
            )
            facade.send(intent: FeeItemManagementIntent.ValueChanged(value: "150"))

            // When
            facade.send(intent: FeeItemManagementIntent.SaveButtonTapped.shared)
            let rejected = FeeItemManagementViewState(facade.currentState(), reader: reader)
            facade.send(intent: FeeItemManagementIntent.ValueChanged(value: "15"))
            let corrected = FeeItemManagementViewState(facade.currentState(), reader: reader)
            facade.close()

            // Then
            #expect(rejected.form?.rejection == .invalidValue(.rateOutOfRange))
            #expect(rejected.form?.value == 150)
            #expect(rejected.form?.isSaving == false)
            #expect(corrected.form?.rejection == nil)
        }
    }

    // spectra-scenario: shared-presentation-store / Loading the current content after a conflict
    /// 驗證項目在別處修改後存檔時表單留著並標示原因，載入最新內容後換成別處的設定
    ///
    /// - Throws: 建立資料庫、寫入主檔或讀取串流失敗時丟出錯誤
    @Test("別處修改後存檔時標示原因，載入最新內容後可以再編輯")
    func send_別處已修改_標示原因並載入最新內容() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let service = SharedLookupTestAccess(environment: environment).service
            _ = try await service.addFeeItem(
                .fixture(name: "包材費", calculation: .fixedAmount, defaultValue: 30)
            )
            let facade = environment.object.makeFeeItemManagementStore()
            facade.send(intent: FeeItemManagementIntent.EditButtonTapped(name: "包材費"))
            _ = try await firstViewState(of: facade) { $0.form != nil }
            _ = try await service.updateFeeItem(
                "包材費",
                .fixture(name: "包材費", calculation: .fixedAmount, defaultValue: 45),
                .refuse
            )
            facade.send(intent: FeeItemManagementIntent.ValueChanged(value: "50"))

            // When
            facade.send(intent: FeeItemManagementIntent.SaveButtonTapped.shared)
            let conflicted = try await firstViewState(of: facade) { $0.form?.problem != nil }
            facade.send(intent: FeeItemManagementIntent.LatestContentRequested.shared)
            let reloaded = try await firstViewState(of: facade) {
                $0.form != nil && $0.form?.problem == nil
            }
            facade.close()

            // Then
            #expect(conflicted.form?.problem == .changedElsewhere)
            #expect(conflicted.form?.value == 50)
            #expect(conflicted.form?.canSubmit == false)
            #expect(reloaded.form?.value == 45)
            #expect(reloaded.form?.canSubmit == true)
        }
    }

    /// 驗證這一頁不會送出輸出，關閉後再送出意圖不改變狀態
    ///
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤
    @Test("沒有輸出，關閉後送出意圖沒有作用")
    func close_關閉後_沒有輸出而且送出意圖沒有作用() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makeFeeItemManagementStore()
            var outputCount: Int64?
            facade.send(intent: FeeItemManagementIntent.AddButtonTapped.shared)
            facade.send(intent: FeeItemManagementIntent.NameChanged(name: "關閉前"))
            for try await count in facade.outputSequence.asAsyncSequence() {
                outputCount = count
                break
            }

            // When
            facade.close()
            facade.send(intent: FeeItemManagementIntent.NameChanged(name: "關閉後"))
            facade.close()

            // Then
            let viewState = FeeItemManagementViewState(facade.currentState(), reader: reader)
            #expect(outputCount == 0)
            #expect(facade.takeOutputs().isEmpty)
            #expect(viewState.form?.name == "關閉前")
        }
    }
}

// MARK: - Nested Types

private extension FeeItemManagementStoreBridgeTests {

    /// 送給共用 Store 的意圖
    typealias FeeItemManagementIntent
        = SharedPresentation.lookups.feeitems.FeeItemManagementIntent
}

// MARK: - Private Method

private extension FeeItemManagementStoreBridgeTests {

    /// 等到狀態符合條件
    ///
    /// - Parameters:
    ///   - facade: 費用項目管理頁的共用 Store
    ///   - condition: 要等的條件
    /// - Returns: 第一個符合條件的畫面值；串流提前結束時是目前的畫面值
    /// - Throws: 讀取串流失敗時丟出錯誤
    func firstViewState(
        of facade: SharedPresentation.lookups.feeitems.FeeItemManagementStoreFacade,
        where condition: (_ viewState: FeeItemManagementViewState) -> Bool
    ) async throws -> FeeItemManagementViewState {
        for try await state in facade.state.asAsyncSequence() {
            let viewState = FeeItemManagementViewState(state, reader: reader)
            if condition(viewState) {
                return viewState
            }
        }
        return FeeItemManagementViewState(facade.currentState(), reader: reader)
    }
}
