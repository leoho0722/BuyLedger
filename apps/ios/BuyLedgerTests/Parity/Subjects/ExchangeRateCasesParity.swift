//
//  ExchangeRateCasesParity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import Foundation

@testable import BuyLedger

/// 匯率回應的案例表：後端的回應讀成的匯率表，以及失敗的分類
struct ExchangeRateCasesParity {

    // MARK: - Properties

    /// 主題名稱
    let name = "exchange-rate-cases"

    /// 輸入是後端的回應原文，不是公式資料，所以不檢查公式的輸入規則
    let appliesInputRules = false
}

// MARK: - Nested Types

extension ExchangeRateCasesParity {

    /// 案例輸入
    struct Input: Codable {

        /// 請求的基準幣別代碼
        var baseCurrencyCode: String

        /// 後端對每個請求的回應；缺值代表傳輸失敗
        @ExplicitNull var response: ParityHTTPResponse?
    }

    /// 一個幣別的匯率
    struct Rate: Codable {

        /// 幣別代碼
        var currencyCode: String

        /// 匯率的正規化十進位字串
        var rate: String
    }

    /// 匯率表
    struct Table: Codable {

        /// 供應商公布匯率的時間
        var timestampEpochMillis: Int64

        /// 基準幣別代碼
        var baseCurrencyCode: String

        /// 各幣別的匯率，依代碼排序
        var rates: [Rate]

        /// 匯率供應商的顯示名稱；後端沒有提供時為缺值
        @ExplicitNull var source: String?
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

    /// 先是讀得出匯率的回應，再是內容不符合契約的回應與各類失敗
    var cases: [ParityCase<Input>] {
        rateCases + unreadableCases + failureCases
    }

    /// 以交給共用程式碼的 `SharedExchangeRateProvider` 讀取案例的回應
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 匯率表或失敗的類別
    /// - Throws: 回應無法建立時拋出 `ParityFixtureError.invalidInput`
    func evaluate(_ input: Input) async throws(ParityFixtureError) -> Expected {
        do {
            let httpClient = try BackendClientTestSupport().makeHTTPClient(
                respondingWith: input.response
            )
            let backend = BackendClientTestSupport().makeClient(httpClient: httpClient)
            let provider = SharedExchangeRateProvider { ExchangeRateService(backend: backend) }
            let result = try await provider.fetchLatest(baseCurrencyCode: input.baseCurrencyCode)

            switch result.sealedType() {
            case .success(let success):
                return Expected(
                    table: table(of: success.value.table),
                    failure: nil,
                    requestCount: httpClient.dataCallCount
                )

            case .failed(let failed):
                return Expected(
                    table: nil,
                    failure: ParityNetworkFailure(failed.value.failure),
                    requestCount: httpClient.dataCallCount
                )
            }
        } catch {
            throw .invalidInput(reason: "\(error)")
        }
    }
}

// MARK: - Private Method

private extension ExchangeRateCasesParity {

    /// 讀得出匯率表的回應
    var rateCases: [ParityCase<Input>] {
        [
            fetch(
                "rates keep their value",
                response: rates(
                    #"{"BTC":"0.000012","JPY":"4.7123","KRW":"44.0500","TWD":"1"}"#
                )
            ),
            // 這個匯率經過二進位浮點數就會少掉位數
            fetch(
                "rate with more digits than a double holds",
                response: rates(#"{"USD":"1.2345678901234567891"}"#)
            ),
            fetch(
                "smallest and largest rate",
                response: rates(
                    #"""
                    {"BTC":"0.00000000000000000001","VND":"999999999999999.99999999999999999999"}
                    """#
                )
            ),
            fetch(
                "another provider",
                response: rates(#"{"JPY":"4.7123"}"#, source: "Another Provider")
            ),
            fetch("no source", response: rates(#"{"JPY":"4.7123"}"#, source: nil)),
            fetch(
                "no time of the next update",
                response: ParityHTTPResponse(
                    body: #"{"base":"TWD","updatedAt":1700000000,"rates":{"JPY":"4.7123"}}"#
                )
            ),
            fetch(
                "unknown fields",
                response: ParityHTTPResponse(
                    body: #"""
                    {"base":"TWD","updatedAt":1700000000,"nextUpdateAt":1700086400,\#
                    "source":"Example Rates","rates":{"JPY":"4.7123"},"added":{"later":[1]}}
                    """#
                )
            ),
        ]
    }

    /// 狀態碼是 200，內容不符合契約的回應
    var unreadableCases: [ParityCase<Input>] {
        [
            fetch("rate with a trailing letter", response: rates(#"{"JPY":"4.7abc"}"#)),
            fetch("rate with a leading zero", response: rates(#"{"JPY":"04.7"}"#)),
            fetch("rate with a plus sign", response: rates(#"{"JPY":"+4.7"}"#)),
            fetch("rate in exponent notation", response: rates(#"{"JPY":"1e-5"}"#)),
            fetch("zero rate", response: rates(#"{"JPY":"0"}"#)),
            fetch("empty rate", response: rates(#"{"JPY":""}"#)),
            fetch("rate written as a number", response: rates(#"{"JPY":4.7123}"#)),
            fetch(
                "one unreadable rate among readable ones",
                response: rates(#"{"JPY":"4.7123","USD":"abc"}"#)
            ),
            fetch(
                "response base differs from the request",
                base: "USD",
                response: rates(#"{"JPY":"4.7123"}"#)
            ),
            fetch(
                "missing base",
                response: ParityHTTPResponse(
                    body: #"{"updatedAt":1700000000,"rates":{"JPY":"4.7123"}}"#
                )
            ),
            fetch(
                "missing time of the rates",
                response: ParityHTTPResponse(body: #"{"base":"TWD","rates":{"JPY":"4.7123"}}"#)
            ),
            // 換算成毫秒會超出 64 位元整數
            fetch(
                "time of the rates out of range",
                response: ParityHTTPResponse(
                    body: #"""
                    {"base":"TWD","updatedAt":9223372036854775807,"rates":{"JPY":"4.7123"}}
                    """#
                )
            ),
            fetch(
                "missing rates",
                response: ParityHTTPResponse(body: #"{"base":"TWD","updatedAt":1700000000}"#)
            ),
            fetch("body that is not json", response: ParityHTTPResponse(body: "<html></html>")),
        ]
    }

    /// 沒有取得回應內容的失敗
    var failureCases: [ParityCase<Input>] {
        [
            fetch(
                "unsupported base",
                base: "USD",
                response: serviceError(statusCode: 404, code: "unsupported_base")
            ),
            fetch(
                "rates unavailable",
                response: serviceError(statusCode: 503, code: "rates_unavailable")
            ),
            fetch(
                "unknown error code",
                response: serviceError(statusCode: 500, code: "added_later")
            ),
            fetch(
                "too many requests at the API gateway",
                response: ParityHTTPResponse(
                    statusCode: 429,
                    body: #"{"message":"Too Many Requests"}"#
                )
            ),
            fetch(
                "every request answered with status 401",
                response: serviceError(statusCode: 401, code: "app_check_invalid")
            ),
            fetch("transport failure", response: nil),
        ]
    }

    /// 建立取得匯率的案例
    ///
    /// - Parameters:
    ///   - name: 案例名稱
    ///   - base: 請求的基準幣別代碼
    ///   - response: 後端對每個請求的回應，`nil` 代表傳輸失敗
    /// - Returns: 取得匯率的案例
    func fetch(
        _ name: String,
        base: String = "TWD",
        response: ParityHTTPResponse?
    ) -> ParityCase<Input> {
        ParityCase(name: name, input: Input(baseCurrencyCode: base, response: response))
    }

    /// 建立以新台幣為基準的成功回應
    ///
    /// - Parameters:
    ///   - rates: `rates` 欄位的 JSON 原文
    ///   - source: 匯率供應商的顯示名稱，`nil` 代表回應沒有這個欄位
    /// - Returns: HTTP 200 的回應
    func rates(_ rates: String, source: String? = "Example Rates") -> ParityHTTPResponse {
        let sourceField = source.map { #""source":"\#($0)","# } ?? ""
        return ParityHTTPResponse(
            body: #"""
            {"base":"TWD","updatedAt":1700000000,"nextUpdateAt":1700086400,\#
            \#(sourceField)"rates":\#(rates)}
            """#
        )
    }

    /// 建立後端回報錯誤的回應
    ///
    /// - Parameters:
    ///   - statusCode: HTTP 狀態碼
    ///   - code: 後端的錯誤代碼
    /// - Returns: 契約格式的錯誤回應
    func serviceError(statusCode: Int, code: String) -> ParityHTTPResponse {
        ParityHTTPResponse(
            statusCode: statusCode,
            body: #"{"error":{"code":"\#(code)","message":"Test error."}}"#
        )
    }

    /// 把共用程式碼收到的匯率表寫成案例表的欄位
    ///
    /// - Parameter table: 平台能力交回的匯率表
    /// - Returns: 依幣別代碼排序的匯率表
    func table(of table: SharedCapabilities.ExchangeRateTable) -> Table {
        Table(
            timestampEpochMillis: table.timestampEpochMillis,
            baseCurrencyCode: table.baseCurrencyCode,
            rates: table.rates
                .map { Rate(currencyCode: $0.currencyCode, rate: $0.rate) }
                .sorted { $0.currencyCode < $1.currencyCode },
            source: table.source
        )
    }
}
