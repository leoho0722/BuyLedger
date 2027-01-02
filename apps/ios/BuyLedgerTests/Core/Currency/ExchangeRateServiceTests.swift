//
//  ExchangeRateServiceTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/26.
//

import Foundation
import Testing

@testable import BuyLedger

/// `ExchangeRateService` 的單元測試，涵蓋契約樣本的解碼與請求的對象；錯誤分類由案例表涵蓋
struct ExchangeRateServiceTests {

    // MARK: - Properties

    /// 後端用戶端與測試回應的建立方式
    private let backendSupport = BackendClientTestSupport()

    // spectra-scenario: backend-client-access / Observing the network traffic
    /// 驗證只送出一個請求，對象是後端，不是匯率供應商
    ///
    /// - Throws: 讀不到契約的樣本或讀取匯率失敗時丟出錯誤
    @Test
    func fetchLatest_讀取匯率_只向後端送出一個請求() async throws {
        // Given
        let httpClient = try makeHTTPClient(sample: "exchange-rates.json")
        let service = makeService(httpClient: httpClient)

        // When
        _ = try await service.fetchLatest(.twd)

        // Then
        #expect(
            httpClient.dataReceivedArguments.map { $0.url?.absoluteString }
                == ["https://backend.example.invalid/v1/exchange-rates/TWD"]
        )
    }

    // spectra-scenario: backend-client-access / A rate keeps its exact value
    // spectra-scenario: backend-client-access / The backend adds fields and a provider
    // spectra-scenario: backend-client-access / The published contract changes
    // spectra-scenario: backend-client-access / The provider has not published new rates
    // spectra-scenario: quote-pricing-formula / A rate received from the exchange rate service
    /// 驗證契約的樣本和多了不認得欄位的未來版讀出相同的快照：匯率等於回應文字的數值，日期是供應商公布的時間
    ///
    /// - Parameter sample: 樣本的檔名
    /// - Throws: 讀不到契約的樣本或讀取匯率失敗時丟出錯誤
    @Test(arguments: ["exchange-rates.json", "future/exchange-rates.json"])
    func fetchLatest_契約樣本與未來版_讀出相同的快照(sample: String) async throws {
        // Given
        let service = makeService(httpClient: try makeHTTPClient(sample: sample))

        // When
        let snapshot = try await service.fetchLatest(.twd)

        // Then
        #expect(
            snapshot == FXRateSnapshot(
                date: Date(timeIntervalSince1970: 1_766_534_401),
                base: .twd,
                rates: [
                    CurrencyCode(rawValue: "BTC"): Decimal(literal: "0.000012"),
                    .jpy: Decimal(literal: "4.7123"),
                    .krw: Decimal(literal: "44.05"),
                    .twd: 1,
                    .usd: Decimal(literal: "0.03174"),
                ],
                source: "ExchangeRate-API"
            )
        )
    }

    // spectra-scenario: backend-client-access / The response names no provider
    /// 驗證沒有來源的樣本照常讀出匯率，不補上供應商名稱
    ///
    /// - Parameter sample: 樣本的檔名
    /// - Throws: 讀不到契約的樣本或讀取匯率失敗時丟出錯誤
    @Test(arguments: [
        "exchange-rates-without-source.json",
        "future/exchange-rates-without-source.json",
    ])
    func fetchLatest_沒有來源的樣本_讀出匯率而來源為空(sample: String) async throws {
        // Given
        let service = makeService(httpClient: try makeHTTPClient(sample: sample))

        // When
        let snapshot = try await service.fetchLatest(.twd)

        // Then
        #expect(snapshot.source == nil)
        #expect(snapshot.rates[.jpy] == Decimal(literal: "4.7123"))
    }

    // spectra-scenario: network-error-handling / A decoding failure keeps the decoding error
    // spectra-scenario: network-error-handling / A decoding failure keeps the decoding error / Missing required field
    /// 驗證缺少匯率時間時分類為解碼錯誤，帶著解碼器回報的錯誤
    ///
    /// - Throws: 建立回應失敗，或沒有取得預期的錯誤時丟出錯誤
    @Test
    func fetchLatest_缺少匯率時間_帶著解碼器的錯誤() async throws {
        // Given
        let body = Data(#"{"base":"TWD","rates":{"JPY":"4.7123"}}"#.utf8)
        let httpClient = MockHTTPClient()
        httpClient.dataResult = .success(try backendSupport.makeHTTPResponse(body: body))
        let service = makeService(httpClient: httpClient)
        let decoderError = #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(TimeOnlyResponse.self, from: body)
        }
        let expected = try #require(decoderError) as NSError
        var actualError: APIError?

        // When
        do {
            _ = try await service.fetchLatest(.twd)
        } catch {
            actualError = error
        }

        // Then
        let error = try #require(actualError)
        let underlying = try #require(error.underlyingError)
        #expect(ParityNetworkFailure(error).kind == .decoding)
        #expect(underlying.domain == NSCocoaErrorDomain)
        #expect(underlying.code == CocoaError.Code.coderValueNotFound.rawValue)
        #expect(underlying.localizedDescription == expected.localizedDescription)
        #expect(httpClient.dataCallCount == 1)
    }
}

// MARK: - Nested Types

extension ExchangeRateServiceTests {

    /// 只讀取匯率時間的回應，用來取得缺少這個欄位時解碼器的說明
    struct TimeOnlyResponse: Decodable {

        /// 供應商公布匯率的時間
        let updatedAt: Int64
    }
}

// MARK: - Private Method

private extension ExchangeRateServiceTests {

    /// 建立以契約樣本作答的 HTTP client
    ///
    /// - Parameter sample: 樣本的檔名
    /// - Returns: 已設定回應的 HTTP client
    /// - Throws: 讀不到樣本或無法建立回應時丟出錯誤
    func makeHTTPClient(sample: String) throws -> MockHTTPClient {
        let httpClient = MockHTTPClient()
        httpClient.dataResult = .success(
            try backendSupport.makeHTTPResponse(body: BackendContractSampleReader().read(sample))
        )
        return httpClient
    }

    /// 建立正式 Service
    ///
    /// - Parameter httpClient: 替後端作答的 HTTP client
    /// - Returns: 使用測試替身的正式 Service
    func makeService(httpClient: MockHTTPClient) -> ExchangeRateService {
        ExchangeRateService(backend: backendSupport.makeClient(httpClient: httpClient))
    }
}
