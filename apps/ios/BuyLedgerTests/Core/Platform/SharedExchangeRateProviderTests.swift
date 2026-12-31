//
//  SharedExchangeRateProviderTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import Foundation
import Testing

@testable import BuyLedger

/// `SharedExchangeRateProvider` 轉換匯率表與失敗類別的單元測試
@Suite(.timeLimit(.hangLimit))
struct SharedExchangeRateProviderTests {

    /// 驗證匯率以正規化十進位字串交出，時間換成毫秒，來源與基準幣別維持原樣
    ///
    /// - Throws: 讀取匯率失敗時丟出錯誤
    @Test("匯率以正規化十進位字串交出，時間換成毫秒")
    func fetchLatest_取得快照_轉成匯率表() async throws {
        // Given
        let requested = LockedValue<[CurrencyCode]>([])
        let provider = SharedExchangeRateProvider {
            ExchangeRateService(fetchLatest: { base throws(APIError) in
                requested.withValue { $0.append(base) }
                return FxRateSnapshot(
                    date: Date(timeIntervalSince1970: 1_700_000_000.5),
                    base: base,
                    rates: [
                        .jpy: Decimal(literal: "4.7500"),
                        .usd: Decimal(literal: "0.031250000001"),
                    ],
                    source: "Example Rates"
                )
            })
        }

        // When
        let result = try await provider.fetchLatest(baseCurrencyCode: "TWD")

        // Then
        guard case .success(let success) = result.sealedType() else {
            Issue.record("取得匯率卻回傳失敗")
            return
        }
        let table = success.value.table
        #expect(table.timestampEpochMillis == 1_700_000_000_500)
        #expect(table.baseCurrencyCode == "TWD")
        #expect(table.source == "Example Rates")
        #expect(
            table.rates.map { "\($0.currencyCode):\($0.rate)" }.sorted()
                == ["JPY:4.75", "USD:0.031250000001"]
        )
        #expect(requested.value == [.twd])
    }

    /// 驗證每一種 `APIError` 都交回自己的類別
    ///
    /// - Parameter testCase: 底層錯誤與預期的類別
    /// - Throws: 讀取匯率失敗時丟出錯誤
    @Test("每一種 APIError 交回對應的失敗類別", arguments: NetworkFailureTestSupport().makeCases())
    func fetchLatest_服務失敗_交回對應的類別(testCase: NetworkFailureTestSupport.Case) async throws {
        // Given
        let provider = SharedExchangeRateProvider {
            ExchangeRateService(fetchLatest: { _ throws(APIError) in
                throw testCase.error
            })
        }

        // When
        let result = try await provider.fetchLatest(baseCurrencyCode: "TWD")

        // Then
        guard case .failed(let failed) = result.sealedType() else {
            Issue.record("服務失敗卻回傳匯率表")
            return
        }
        #expect(NetworkFailureTestSupport().label(of: failed.value.failure) == testCase.label)
    }

    /// 驗證呼叫端取消時立刻返回取消錯誤，底層因取消丟出的傳輸錯誤不當成失敗結果
    @Test("取消後立刻返回取消錯誤，不交回失敗結果")
    func fetchLatest_呼叫端取消_丟出取消錯誤() async {
        // Given
        let started = Signal()
        let provider = KotlinReference(
            SharedExchangeRateProvider {
                ExchangeRateService(fetchLatest: { _ throws(APIError) in
                    started.send()
                    try? await Signal().sleepUntilCancelled()  // 只等取消，結束原因不需要
                    throw APIError.transport(
                        underlying: TestErrors().makeUnderlyingError(message: "cancelled")
                    )
                })
            }
        )
        let task = Task { _ = try await provider.object.fetchLatest(baseCurrencyCode: "TWD") }
        await started.wait()

        // When
        task.cancel()

        // Then
        await #expect(throws: CancellationError.self) { try await task.value }
    }

    /// 驗證建立能力時不取用匯率服務
    @Test("建立時不取用匯率服務")
    func init_建立能力_不取用服務() {
        // Given
        let accessCount = LockedValue(0)

        // When
        _ = SharedExchangeRateProvider {
            accessCount.withValue { $0 += 1 }
            return ExchangeRateService.unset
        }

        // Then
        #expect(accessCount.value == 0)
    }
}
