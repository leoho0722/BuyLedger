//
//  ExchangeRateCasesParity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import ComposableArchitecture
import Foundation

@testable import BuyLedger

/// 匯率回應的案例表：回應原文讀成的匯率表，以及錯誤回應的分類
struct ExchangeRateCasesParity {

    // MARK: - Properties

    /// 主題名稱
    let name = "exchange-rate-cases"

    /// 輸入是服務回應的原文，不是公式資料，所以不檢查公式的輸入規則
    let appliesInputRules = false

    /// 每個案例的目前時間，回應沒有時間時用它
    private let nowEpochMillis: Int64 = 1_800_000_000_000
}

// MARK: - Nested Types

extension ExchangeRateCasesParity {

    /// 案例輸入
    struct Input: Codable {

        /// 請求的基準幣別代碼
        var baseCurrencyCode: String

        /// 設定裡的 API 金鑰；沒有設定為缺值
        @ExplicitNull var apiKey: String?

        /// 目前時間
        var nowEpochMillis: Int64

        /// 服務的回應；缺值代表傳輸失敗
        @ExplicitNull var response: ParityHTTPResponse?
    }

    /// 一個幣別的匯率
    struct Rate: Codable {

        /// 幣別代碼
        var currencyCode: String

        /// 匯率的十進位字串
        var rate: CanonicalDecimal
    }

    /// 匯率表
    struct Table: Codable {

        /// 匯率的時間
        var timestampEpochMillis: Int64

        /// 基準幣別代碼
        var baseCurrencyCode: String

        /// 各幣別的匯率，依代碼排序
        var rates: [Rate]
    }

    /// 案例結果
    struct Expected: Codable {

        /// 取得成功的匯率表；失敗時為缺值
        @ExplicitNull var table: Table?

        /// 失敗的類別；成功時為缺值
        @ExplicitNull var failure: ParityNetworkFailure?

        /// 送出請求的次數
        var requestCount: Int
    }
}

// MARK: - ParitySubjectProtocol

extension ExchangeRateCasesParity: ParitySubjectProtocol {

    /// 先是讀得出匯率的回應，再是各類失敗
    var cases: [ParityCase<Input>] {
        rateCases + failureCases
    }

    /// 以現行 `ExchangeRateService` 讀取案例的回應
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 匯率表或失敗的類別
    /// - Throws: 回應無法建立時拋出 `ParityFixtureError.invalidInput`
    func evaluate(_ input: Input) async throws(ParityFixtureError) -> Expected {
        let httpClient: MockHTTPClient
        do {
            httpClient = try CurrencyMetadataServiceTestSupport.makeHTTPClient(
                respondingWith: input.response
            )
        } catch {
            throw .invalidInput(reason: "\(error)")
        }
        let configurationStore = CurrencyMetadataServiceTestSupport.makeConfigurationStore(
            apiKey: input.apiKey
        )
        let service = withDependencies {
            $0.httpClient = httpClient
            $0.appConfigurationStore = configurationStore
            $0.date = .constant(EpochMilliseconds(input.nowEpochMillis).date)
        } operation: {
            ExchangeRateService.liveValue
        }

        do throws(APIError) {
            let snapshot = try await service.fetchLatest(
                CurrencyCode(rawValue: input.baseCurrencyCode)
            )
            return Expected(
                table: table(of: snapshot),
                failure: nil,
                requestCount: httpClient.dataCallCount
            )
        } catch {
            return Expected(
                table: nil,
                failure: ParityNetworkFailure(error),
                requestCount: httpClient.dataCallCount
            )
        }
    }
}

// MARK: - Private Method

private extension ExchangeRateCasesParity {

    /// 讀得出匯率表的回應
    var rateCases: [ParityCase<Input>] {
        [
            fetch(
                "rates keep their text",
                response: rates(#"{"TWD":1,"JPY":4.7123,"KRW":42.1537,"USD":0.0308}"#)
            ),
            // 這個匯率經過二進位浮點數就會少掉位數
            fetch(
                "rate with more digits than a double holds",
                response: rates(#"{"USD":1.2345678901234567891}"#)
            ),
            fetch("rates in exponent notation", response: rates(#"{"JPY":2.5E-5,"VND":8E2}"#)),
            fetch("zero rate", response: rates(#"{"USD":0}"#)),
            fetch(
                "missing timestamp",
                response: .success(#"{"result":"success","conversion_rates":{"JPY":4.7123}}"#)
            ),
            fetch(
                "response base differs from the request",
                base: "USD",
                response: rates(#"{"JPY":152.5}"#)
            ),
            fetch("missing rates", response: .success(#"{"result":"success"}"#)),
        ]
    }

    /// 取不到匯率表的回應
    var failureCases: [ParityCase<Input>] {
        [
            fetch("invalid key", response: serviceError("invalid-key")),
            fetch("inactive account", response: serviceError("inactive-account")),
            fetch("quota reached", response: serviceError("quota-reached")),
            fetch("unsupported code", response: serviceError("unsupported-code")),
            fetch("error without a type", response: .success(#"{"result":"error"}"#)),
            fetch("unrecognized result", response: .success(#"{"result":"partial"}"#)),
            fetch("forbidden", response: ParityHTTPResponse(statusCode: 403, body: "")),
            fetch("server error", response: ParityHTTPResponse(statusCode: 500, body: "")),
            fetch("missing result", response: .success(#"{"base_code":"TWD"}"#)),
            fetch("body that is not json", response: .success("<html></html>")),
            fetch("rate written as a string", response: rates(#"{"JPY":"4.7123"}"#)),
            fetch("transport failure", response: nil),
            fetch("missing api key", apiKey: nil, response: rates("{}")),
            fetch(
                "api key with a control character",
                apiKey: "test-api\nkey",
                response: rates("{}")
            ),
        ]
    }

    /// 建立取得匯率的案例
    ///
    /// - Parameters:
    ///   - name: 案例名稱
    ///   - base: 請求的基準幣別代碼
    ///   - apiKey: 設定裡的 API 金鑰
    ///   - response: 服務的回應，`nil` 代表傳輸失敗
    /// - Returns: 取得匯率的案例
    func fetch(
        _ name: String,
        base: String = "TWD",
        apiKey: String? = "test-api-key",
        response: ParityHTTPResponse?
    ) -> ParityCase<Input> {
        ParityCase(
            name: name,
            input: Input(
                baseCurrencyCode: base,
                apiKey: apiKey,
                nowEpochMillis: nowEpochMillis,
                response: response
            )
        )
    }

    /// 建立以新台幣為基準、帶時間的成功回應
    ///
    /// - Parameter conversionRates: `conversion_rates` 欄位的 JSON 原文
    /// - Returns: HTTP 200 的回應
    func rates(_ conversionRates: String) -> ParityHTTPResponse {
        .success(
            #"""
            {"result":"success","time_last_update_unix":1700000000,"base_code":"TWD",\#
            "conversion_rates":\#(conversionRates)}
            """#
        )
    }

    /// 建立服務回報錯誤的回應
    ///
    /// - Parameter type: 服務的錯誤代碼
    /// - Returns: HTTP 200 的錯誤回應
    func serviceError(_ type: String) -> ParityHTTPResponse {
        .success(#"{"result":"error","error-type":"\#(type)"}"#)
    }

    /// 把匯率快照寫成案例表的欄位
    ///
    /// - Parameter snapshot: 現行服務讀到的匯率快照
    /// - Returns: 依幣別代碼排序的匯率表
    func table(of snapshot: FxRateSnapshot) -> Table {
        Table(
            timestampEpochMillis: EpochMilliseconds(snapshot.date).value,
            baseCurrencyCode: snapshot.base.rawValue,
            rates: snapshot.rates
                .map { Rate(currencyCode: $0.key.rawValue, rate: CanonicalDecimal($0.value)) }
                .sorted { $0.currencyCode < $1.currencyCode }
        )
    }
}
