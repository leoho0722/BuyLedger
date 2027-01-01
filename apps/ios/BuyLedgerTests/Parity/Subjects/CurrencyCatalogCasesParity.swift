//
//  CurrencyCatalogCasesParity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedCapabilities
import BuyLedgerSharedMigration
import Foundation
import Testing

@testable import BuyLedger

/// 幣別清單快取的案例表：快取是否過期、刷新的結果，以及失敗時快取保留的內容
struct CurrencyCatalogCasesParity {

    // MARK: - Properties

    /// 主題名稱
    let name = "currency-catalog-cases"

    /// 輸入是後端的回應原文，不是公式資料，所以不檢查公式的輸入規則
    let appliesInputRules = false

    /// 每個案例的目前時間，整秒才能原樣存進快取再讀回
    private let nowEpochMillis: Int64 = 1_800_000_000_000

    /// 快取的有效秒數，和 App 使用的值相同
    private let maxAgeSeconds: Int64 = 604_800

    /// 三個幣別的成功回應
    private let successBody = #"{"updatedAt":1700000000,"codes":["TWD","JPY","USD"]}"#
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

        /// 後端回傳空清單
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

        /// 後端對每個請求的回應；缺值代表傳輸失敗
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

        /// 刷新之後讀到的幣別代碼，依交給共用程式碼的順序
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
        let success = ParityHTTPResponse(body: successBody)
        return [
            refresh("no cache", cachedCodes: nil, response: success),
            refresh("expired cache", response: success),
            refresh("cache one second younger than the limit", age: 604_799, response: success),
            refresh("cache exactly at the age limit", age: 604_800, response: success),
            refresh("cache updated later than now", age: -60, response: success),
            refresh(
                "empty codes",
                response: ParityHTTPResponse(body: #"{"updatedAt":1700000000,"codes":[]}"#)
            ),
            refresh(
                "missing codes",
                response: ParityHTTPResponse(body: #"{"updatedAt":1700000000}"#)
            ),
            refresh(
                "missing time of the list",
                response: ParityHTTPResponse(body: #"{"codes":["KRW"]}"#)
            ),
            refresh(
                "unknown fields",
                response: ParityHTTPResponse(
                    body: #"{"updatedAt":1700000000,"codes":["KRW"],"added":{"later":1}}"#
                )
            ),
            refresh("unreadable body", response: ParityHTTPResponse(body: "<html></html>")),
            refresh(
                "list unavailable",
                response: serviceError(statusCode: 503, code: "rates_unavailable")
            ),
            refresh(
                "unknown error code",
                response: serviceError(statusCode: 500, code: "added_later")
            ),
            refresh(
                "every request answered with status 401",
                response: serviceError(statusCode: 401, code: "app_check_invalid")
            ),
            refresh("transport failure", response: nil),
            refresh("no cache and transport failure", cachedCodes: nil, response: nil),
            refresh("cache read failure", response: success, storageFailure: .read),
            refresh("cache write failure", response: success, storageFailure: .write),
        ]
    }

    /// 以交給共用程式碼的 `SharedCurrencyCatalogProvider` 刷新資料庫中的快取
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
    ///   - response: 後端對每個請求的回應，`nil` 代表傳輸失敗
    ///   - storageFailure: 要讓哪一個快取操作失敗
    /// - Returns: 刷新案例
    func refresh(
        _ name: String,
        cachedCodes: [String]? = ["TWD", "USD"],
        age: Int64 = 1_000_000,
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
                response: response,
                storageFailure: storageFailure
            )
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

    /// 放入快取、刷新，再讀回快取
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 刷新的結果與刷新後的快取
    /// - Throws: 無法準備資料庫、回應或讀回快取時拋出底層錯誤
    func replay(_ input: Input) async throws -> Expected {
        let directory = try TemporaryLedgerDirectory()
        let environment = KotlinReference(SharedLedgerTestSupport().makeEnvironment(in: directory))
        _ = try await environment.object.makeLegacyImportSession().begin()
        let cache = SharedCurrencyCache(environment: environment)
        if let codes = input.cachedCodes, let cachedAt = input.cachedAtEpochMillis {
            try await cache.replaceAll(codes, updatedAt: EpochMilliseconds(cachedAt).date)
        }

        let httpClient = try BackendClientTestSupport().makeHTTPClient(
            respondingWith: input.response
        )
        let service = CurrencyMetadataServiceTestSupport().makeService(
            environment: environment,
            httpClient: httpClient,
            now: EpochMilliseconds(input.nowEpochMillis).date
        )
        let provider = SharedCurrencyCatalogProvider(
            makeService: { service },
            record: { error in
                Issue.record("讀回快取失敗：\(error)")
            }
        )
        try breakStorage(input.storageFailure, in: directory)
        let result = try await provider.refreshIfStale(maxAgeSeconds: input.maxAgeSeconds)
        try restoreStorage(input.storageFailure, in: directory)

        let (outcome, failure) = classification(of: result)
        let codes = try await provider.cachedCodes()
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

    /// 把共用程式碼收到的結果寫成案例表的欄位
    ///
    /// - Parameter result: 平台能力交回的刷新結果
    /// - Returns: 刷新的結果，以及取得清單失敗的類別
    func classification(
        of result: any SharedCapabilities.CurrencyRefreshResult
    ) -> (outcome: Outcome, failure: ParityNetworkFailure?) {
        switch result.sealedType() {
        case .refreshed:
            return (.refreshed, nil)

        case .stillFresh:
            return (.stillFresh, nil)

        case .networkFailed(let failed):
            return (.networkFailed, ParityNetworkFailure(failed.value.failure))

        case .emptyResponse:
            return (.emptyResponse, nil)

        case .storageFailed:
            return (.storageFailed, nil)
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
        try SQLiteTestDatabase(
            url: directory.locations.sharedDatabaseDirectory.appending(path: "BuyLedger-shared.db")
        ).execute(statement)
    }
}
