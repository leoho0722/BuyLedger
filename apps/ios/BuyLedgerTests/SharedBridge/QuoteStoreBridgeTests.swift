//
//  QuoteStoreBridgeTests.swift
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

/// Swift 端經外觀類別使用報價頁共用 Store 的單元測試
///
/// - Note: 狀態沒有送出時串流不會結束，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct QuoteStoreBridgeTests {

    // MARK: - Properties

    /// 收下讀不懂的欄位紀錄
    private let faults = EventLog()

    /// 測試使用的數值讀取器，紀錄寫進 `faults`
    private let reader: SharedFieldReader

    // MARK: - Init

    /// 建立把紀錄寫進 `faults` 的讀取器
    init() {
        let faults = faults
        reader = SharedFieldReader(screenName: "報價頁", record: { faults.append($0) })
    }

    /// 驗證 Swift 寫入的費用項目由共用 Store 讀出並帶入，以新台幣輸入後算出售價、獲利與明細
    ///
    /// - Throws: 建立資料庫、寫入主檔或讀取串流失敗時丟出錯誤
    @Test("讀到主檔與匯率後，以新台幣輸入算出售價與明細")
    func makeQuoteStore_寫入自動帶入的費用_算出售價與明細() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            _ = try await SharedLookupTestAccess(environment: environment).service.addFeeItem(
                .fixture(
                    name: "包材費",
                    calculation: .fixedAmount,
                    defaultValue: 30,
                    appliesToNewOrders: true
                )
            )
            let facade = environment.object.makeQuoteStore()
            let initial = QuoteViewState(facade.currentState(), reader: reader)
            for try await state in facade.state.asAsyncSequence() {
                let viewState = QuoteViewState(state, reader: reader)
                if !viewState.isLoadingRates, !viewState.fees.isEmpty {
                    break
                }
            }
            let loaded = QuoteViewState(facade.currentState(), reader: reader)

            // When
            facade.send(intent: SharedPresentation.quote.QuoteIntent.CurrencySelected(code: "TWD"))
            facade.send(intent: QuoteViewState.FocusedField.itemPrice.changeIntent(value: 970))
            facade.send(
                intent: QuoteViewState.FocusedField.targetMarginPercent.changeIntent(value: 50)
            )
            let priced = QuoteViewState(facade.currentState(), reader: reader)
            facade.close()

            // Then
            #expect(initial.isLoadingRates)
            #expect(
                loaded.fees == [QuoteFeeItem(name: "包材費", calculation: .fixedAmount, value: 30)]
            )
            #expect(
                loaded.rateUnavailableReason?.key
                    == "quote.calculator.message.exchangeRateAvailable"
            )
            guard case .available(let result) = priced.estimate else {
                Issue.record("以新台幣輸入時應該算得出報價，實際是 \(priced.estimate)")
                return
            }
            #expect(result.suggestedTWD == 2_000)
            #expect(result.profit == QuotePriceResult.Profit(amountTWD: 1_000, marginPercent: 50))
            #expect(result.totalCostTWD == 1_000)
            #expect(result.breakdownItems.map(\.value) == [970, 0, 0, 0, 30])
            #expect(result.breakdownItems.last?.title == .verbatim("包材費"))
            #expect(faults.events == [])
        }
    }

    /// 驗證這一頁不會送出輸出，關閉後再送出意圖不改變狀態
    ///
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤
    @Test("沒有輸出，關閉後送出意圖沒有作用")
    func close_關閉後_沒有輸出而且送出意圖沒有作用() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let field = QuoteViewState.FocusedField.itemPrice
            let facade = environment.object.makeQuoteStore()
            var outputCount: Int64?
            facade.send(intent: field.changeIntent(value: 100))
            for try await count in facade.outputSequence.asAsyncSequence() {
                outputCount = count
                break
            }

            // When
            facade.close()
            facade.send(intent: field.changeIntent(value: 200))
            facade.close()

            // Then
            let viewState = QuoteViewState(facade.currentState(), reader: .failingOnUnreadable)
            #expect(outputCount == 0)
            #expect(facade.takeOutputs().isEmpty)
            #expect(viewState.itemPrice == 100)
        }
    }
}
