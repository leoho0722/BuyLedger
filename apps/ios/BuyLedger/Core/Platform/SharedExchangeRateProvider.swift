//
//  SharedExchangeRateProvider.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import Foundation
import KotlinRuntime

/// 以 `ExchangeRateService` 提供共用程式碼的匯率表
///
/// 匯率以正規化十進位字串交出，不經過浮點數
final class SharedExchangeRateProvider: KotlinBase, SharedCapabilities.ExchangeRateProvider {

    // MARK: - Properties

    /// 取用匯率服務
    private let makeService: MakeService

    // MARK: - Init

    /// 指定取用匯率服務的方式，建立時不取用
    ///
    /// - Parameter makeService: 每次讀取匯率時取用匯率服務
    init(makeService: @escaping MakeService) {
        self.makeService = makeService
        super.init()
    }

    // MARK: - Internal Method

    /// 取得最新的匯率表
    ///
    /// - Parameter baseCurrencyCode: 基準幣別代碼
    /// - Returns: 匯率表或失敗的類別
    /// - Throws: 呼叫端被取消而請求失敗時丟出 `CancellationError`
    func fetchLatest(
        baseCurrencyCode: String
    ) async throws -> any SharedCapabilities.ExchangeRateResult {
        let service = makeService()
        do throws(APIError) {
            let snapshot = try await service.fetchLatest(CurrencyCode(rawValue: baseCurrencyCode))
            return SharedCapabilities.ExchangeRateResult.Success(table: table(from: snapshot))
        } catch {
            // 取消時底層丟出傳輸錯誤，不能當成失敗結果交回
            try Task.checkCancellation()
            return SharedCapabilities.ExchangeRateResult.Failed(
                failure: error.sharedNetworkFailure
            )
        }
    }
}

// MARK: - Nested Types

extension SharedExchangeRateProvider {

    /// 取用匯率服務
    ///
    /// - Returns: 目前使用的匯率服務
    typealias MakeService = @Sendable () -> ExchangeRateService
}

// MARK: - Private Method

private extension SharedExchangeRateProvider {

    /// 把匯率快照轉成共用的匯率表
    ///
    /// - Parameter snapshot: 匯率服務交回的快照
    /// - Returns: 同一份內容的匯率表
    func table(from snapshot: FxRateSnapshot) -> SharedCapabilities.ExchangeRateTable {
        SharedCapabilities.ExchangeRateTable(
            timestampEpochMillis: EpochMilliseconds(snapshot.date).value,
            baseCurrencyCode: snapshot.base.rawValue,
            rates: snapshot.rates.map { currency, rate in
                SharedCapabilities.ExchangeRate(
                    currencyCode: currency.rawValue,
                    rate: CanonicalDecimal(rate).text
                )
            },
            source: snapshot.source
        )
    }
}
