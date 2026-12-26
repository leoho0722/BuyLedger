//
//  FxStoreBridgeTests.swift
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

/// Swift 端經外觀類別使用匯率頁共用 Store 的單元測試
///
/// - Note: 狀態沒有送出時串流不會結束，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct FxStoreBridgeTests {

    // MARK: - Properties

    /// 收下讀不懂的欄位紀錄
    private let faults = EventLog()

    /// 測試使用的數值讀取器，紀錄寫進 `faults`
    private let reader: SharedFieldReader

    // MARK: - Init

    /// 建立把紀錄寫進 `faults` 的讀取器
    init() {
        let faults = faults
        reader = SharedFieldReader(screenName: "匯率頁", record: { faults.append($0) })
    }

    /// 驗證建立後在讀取匯率，讀完後帶出平台提供的時間、來源與幣別清單，改選新台幣後換算金額等於輸入金額
    ///
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤
    /// - Note: 替身的匯率表是空的，只有新台幣可以換算
    @Test("讀完匯率後改選新台幣，換算金額等於輸入金額")
    func makeFxStore_讀完匯率後選新台幣_換算金額等於輸入金額() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makeFxStore()
            let initial = FxViewState(facade.currentState(), reader: reader)
            for try await state in facade.state.asAsyncSequence() {
                let viewState = FxViewState(state, reader: reader)
                if !viewState.isLoading, viewState.availableCurrencyCodes.count == 3 {
                    break
                }
            }
            let loaded = FxViewState(facade.currentState(), reader: reader)

            // When
            facade.send(intent: SharedPresentation.fx.FxIntent.CurrencySelected(code: "TWD"))
            facade.send(intent: SharedPresentation.fx.FxIntent.AmountChanged(amount: "1234.5"))
            let converted = FxViewState(facade.currentState(), reader: reader)
            facade.close()

            // Then
            #expect(initial.isLoading)
            #expect(loaded.availableCurrencyCodes == ["JPY", "KRW", "TWD"])
            #expect(loaded.rateDate == Date(timeIntervalSince1970: 0))
            #expect(loaded.rateSource == "Example Rates")
            #expect(loaded.loadFailureMessage == nil)
            #expect(loaded.convertedTWD == nil)
            #expect(converted.convertedTWD == .literal("1234.5"))
            #expect(converted.rate == 1)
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
            let facade = environment.object.makeFxStore()
            var outputCount: Int64?
            facade.send(intent: SharedPresentation.fx.FxIntent.AmountChanged(amount: "100"))
            for try await count in facade.outputSequence.asAsyncSequence() {
                outputCount = count
                break
            }

            // When
            facade.close()
            facade.send(intent: SharedPresentation.fx.FxIntent.AmountChanged(amount: "200"))
            facade.close()

            // Then
            let viewState = FxViewState(facade.currentState(), reader: .failingOnUnreadable)
            #expect(outputCount == 0)
            #expect(facade.takeOutputs().isEmpty)
            #expect(viewState.amount == 100)
        }
    }
}
