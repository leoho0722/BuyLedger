//
//  CurrencyCatalogCasesParity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedMigration
import Foundation
import SQLite3

@testable import BuyLedger

/// 幣別清單快取的案例表：快取是否過期、刷新的結果，以及失敗時快取保留的內容
struct CurrencyCatalogCasesParity {

    // MARK: - Properties

    /// 主題名稱
    let name = "currency-catalog-cases"

    /// 輸入是服務回應的原文，不是公式資料，所以不檢查公式的輸入規則
    let appliesInputRules = false

    /// 每個案例的目前時間，整秒才能原樣存進快取再讀回
    private let nowEpochMillis: Int64 = 1_800_000_000_000

    /// 快取的有效秒數，和 App 使用的值相同
    private let maxAgeSeconds: Int64 = 604_800

    /// 三個幣別的成功回應
    private let successBody = #"""
        {"result":"success","supported_codes":[["TWD","New Taiwan Dollar"],\#
        ["JPY","Japanese Yen"],["USD","United States Dollar"]]}
        """#
}

// MARK: - Nested Types

extension CurrencyCatalogCasesParity {

    /// 讓哪一個快取操作失敗
    enum StorageFailure: String, Codable {

        /// 讀取快取失敗
        case read

        /// 寫入快取失敗
        case write
    }

    /// 刷新的結果
    enum Outcome: String, Codable {

        /// 重新取得清單並存回快取
        case refreshed

        /// 快取還沒過期
        case stillFresh

        /// 取得清單失敗
        case networkFailed

        /// 服務回傳空清單
        case emptyResponse

        /// 快取讀取或寫入失敗
        case storageFailed
    }

    /// 案例輸入
    struct Input: Codable {

        /// 刷新之前快取的幣別代碼；沒有快取為缺值
        @ExplicitNull var cachedCodes: [String]?

        /// 快取的更新時間；沒有快取為缺值
        @ExplicitNull var cachedAtEpochMillis: Int64?

        /// 目前時間
        var nowEpochMillis: Int64

        /// 快取超過幾秒視為過期
        var maxAgeSeconds: Int64

        /// 設定裡的 API 金鑰；沒有設定為缺值
        @ExplicitNull var apiKey: String?

        /// 服務的回應；缺值代表傳輸失敗
        @ExplicitNull var response: ParityHTTPResponse?

        /// 要讓哪一個快取操作失敗；缺值代表都成功
        @ExplicitNull var storageFailure: StorageFailure?
    }

    /// 案例結果
    struct Expected: Codable {

        /// 刷新的結果
        var outcome: Outcome

        /// 取得清單失敗的類別；其他結果為缺值
        @ExplicitNull var failure: ParityNetworkFailure?

        /// 刷新之後讀到的幣別代碼，依服務回傳給畫面的順序
        var codes: [String]

        /// 刷新之後快取的更新時間；沒有快取為缺值
        @ExplicitNull var updatedAtEpochMillis: Int64?

        /// 送出請求的次數
        var requestCount: Int
    }
}

// MARK: - ParitySubjectProtocol

extension CurrencyCatalogCasesParity: ParitySubjectProtocol {

    /// 過期判斷、成功與空清單、各類失敗時的快取內容
    var cases: [ParityCase<Input>] {
        let success = ParityHTTPResponse.success(successBody)
        return [
            refresh("no cache", cachedCodes: nil, response: success),
            refresh("expired cache", response: success),
            refresh("cache one second younger than the limit", age: 604_799, response: success),
            refresh("cache exactly at the age limit", age: 604_800, response: success),
            refresh("cache updated later than now", age: -60, response: success),
            refresh(
                "empty supported codes",
                response: .success(#"{"result":"success","supported_codes":[]}"#)
            ),
            refresh("missing supported codes", response: .success(#"{"result":"success"}"#)),
            refresh(
                "entries without a code",
                response: .success(
                    #"{"result":"success","supported_codes":[[],["KRW","South Korean Won"]]}"#
                )
            ),
            refresh("server error", response: ParityHTTPResponse(statusCode: 500, body: "")),
            refresh("transport failure", response: nil),
            refresh("unreadable body", response: .success("<html></html>")),
            refresh("quota reached", response: serviceError("quota-reached")),
            refresh("invalid key", response: serviceError("invalid-key")),
            refresh("inactive account", response: serviceError("inactive-account")),
            refresh("unsupported code", response: serviceError("unsupported-code")),
            refresh("error without a type", response: .success(#"{"result":"error"}"#)),
            refresh("unrecognized result", response: .success(#"{"result":"partial"}"#)),
            refresh("missing api key", apiKey: nil, response: success),
            refresh(
                "api key with a control character",
                apiKey: "test-api\nkey",
                response: success
            ),
            refresh("no cache and transport failure", cachedCodes: nil, response: nil),
            refresh("cache read failure", response: success, storageFailure: .read),
            refresh("cache write failure", response: success, storageFailure: .write),
        ]
    }

    /// 以現行 `CurrencyMetadataService` 刷新資料庫中的快取
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 刷新的結果與刷新後的快取
    /// - Throws: 無法準備資料庫或讀回快取時拋出 `ParityFixtureError.invalidInput`
    func evaluate(_ input: Input) async throws(ParityFixtureError) -> Expected {
        do {
            return try await replay(input)
        } catch {
            throw .invalidInput(reason: "\(error)")
        }
    }
}

// MARK: - Private Method

private extension CurrencyCatalogCasesParity {

    /// 建立刷新案例
    ///
    /// - Parameters:
    ///   - name: 案例名稱
    ///   - cachedCodes: 已快取的幣別代碼，`nil` 代表沒有快取
    ///   - age: 快取是幾秒前更新的，預設已經過期
    ///   - apiKey: 設定裡的 API 金鑰
    ///   - response: 服務的回應，`nil` 代表傳輸失敗
    ///   - storageFailure: 要讓哪一個快取操作失敗
    /// - Returns: 刷新案例
    func refresh(
        _ name: String,
        cachedCodes: [String]? = ["TWD", "USD"],
        age: Int64 = 1_000_000,
        apiKey: String? = "test-api-key",
        response: ParityHTTPResponse?,
        storageFailure: StorageFailure? = nil
    ) -> ParityCase<Input> {
        ParityCase(
            name: name,
            input: Input(
                cachedCodes: cachedCodes,
                cachedAtEpochMillis: cachedCodes == nil ? nil : nowEpochMillis - age * 1_000,
                nowEpochMillis: nowEpochMillis,
                maxAgeSeconds: maxAgeSeconds,
                apiKey: apiKey,
                response: response,
                storageFailure: storageFailure
            )
        )
    }

    /// 建立服務回報錯誤的回應
    ///
    /// - Parameter type: 服務的錯誤代碼
    /// - Returns: HTTP 200 的錯誤回應
    func serviceError(_ type: String) -> ParityHTTPResponse {
        .success(#"{"result":"error","error-type":"\#(type)"}"#)
    }

    /// 放入快取、刷新，再讀回快取
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 刷新的結果與刷新後的快取
    /// - Throws: 無法準備資料庫、回應或讀回快取時拋出底層錯誤
    func replay(_ input: Input) async throws -> Expected {
        let directory = try TemporaryLedgerDirectory()
        let environment = KotlinReference(SharedLedgerTestSupport.makeEnvironment(in: directory))
        _ = try await environment.object.makeLegacyImportSession().begin()
        let cache = SharedCurrencyCache(environment: environment)
        if let codes = input.cachedCodes, let cachedAt = input.cachedAtEpochMillis {
            try await cache.replaceAll(codes, updatedAt: EpochMilliseconds(cachedAt).date)
        }

        let httpClient = try CurrencyMetadataServiceTestSupport.makeHTTPClient(
            respondingWith: input.response
        )
        let service = CurrencyMetadataServiceTestSupport.makeService(
            environment: environment,
            httpClient: httpClient,
            apiKey: input.apiKey,
            now: EpochMilliseconds(input.nowEpochMillis).date
        )
        try breakStorage(input.storageFailure, in: directory)
        let (outcome, failure) = await refresh(service, maxAgeSeconds: input.maxAgeSeconds)
        try restoreStorage(input.storageFailure, in: directory)

        let codes = try await service.fetchCodes().map(\.rawValue)
        let updatedAt = try await cache.fetch().updatedAt
        try await environment.object.close()
        try directory.remove()
        return Expected(
            outcome: outcome,
            failure: failure,
            codes: codes,
            updatedAtEpochMillis: updatedAt.map { EpochMilliseconds($0).value },
            requestCount: httpClient.dataCallCount
        )
    }

    /// 刷新快取並分類結果
    ///
    /// - Parameters:
    ///   - service: 受測的 Service
    ///   - maxAgeSeconds: 快取的有效秒數
    /// - Returns: 刷新的結果，以及取得清單失敗的類別
    func refresh(
        _ service: CurrencyMetadataService,
        maxAgeSeconds: Int64
    ) async -> (outcome: Outcome, failure: ParityNetworkFailure?) {
        do throws(CurrencyMetadataServiceError) {
            let isUpdated = try await service.refreshIfStale(TimeInterval(maxAgeSeconds))
            return (isUpdated ? .refreshed : .stillFresh, nil)
        } catch {
            switch error {
            case .api(let apiError):
                return (.networkFailed, ParityNetworkFailure(apiError))

            case .persistence(.emptyCodeList):
                return (.emptyResponse, nil)

            case .persistence(.storage):
                return (.storageFailed, nil)
            }
        }
    }

    /// 讓指定的快取操作失敗
    ///
    /// - Parameters:
    ///   - failure: 要失敗的操作；`nil` 時不改變資料庫
    ///   - directory: 共用資料庫所在的暫存目錄
    /// - Throws: 開啟資料庫或執行指令失敗時丟出錯誤
    func breakStorage(_ failure: StorageFailure?, in directory: TemporaryLedgerDirectory) throws {
        switch failure {
        case .read?:
            try execute("ALTER TABLE CurrencyMetadata RENAME TO CurrencyHidden", in: directory)

        case .write?:
            try execute(
                """
                CREATE TRIGGER rejectCurrencies BEFORE INSERT ON CurrencyMetadata
                BEGIN SELECT RAISE(ABORT, 'rejected'); END
                """,
                in: directory
            )

        case nil:
            break
        }
    }

    /// 還原 `breakStorage` 的改變，才讀得到刷新後的快取
    ///
    /// - Parameters:
    ///   - failure: 之前失敗的操作；`nil` 時不改變資料庫
    ///   - directory: 共用資料庫所在的暫存目錄
    /// - Throws: 開啟資料庫或執行指令失敗時丟出錯誤
    func restoreStorage(
        _ failure: StorageFailure?,
        in directory: TemporaryLedgerDirectory
    ) throws {
        switch failure {
        case .read?:
            try execute("ALTER TABLE CurrencyHidden RENAME TO CurrencyMetadata", in: directory)

        case .write?:
            try execute("DROP TRIGGER rejectCurrencies", in: directory)

        case nil:
            break
        }
    }

    /// 以另一個連線在共用資料庫執行指令
    ///
    /// - Parameters:
    ///   - statement: 要執行的 SQL 指令
    ///   - directory: 共用資料庫所在的暫存目錄
    /// - Throws: 開啟資料庫或執行指令失敗時丟出錯誤
    func execute(_ statement: String, in directory: TemporaryLedgerDirectory) throws {
        _ = try SQLiteTestDatabase.firstColumnValues(
            of: statement,
            at: directory.locations.sharedDatabaseDirectory.appending(path: "BuyLedger-shared.db"),
            flags: SQLITE_OPEN_READWRITE
        )
    }
}
