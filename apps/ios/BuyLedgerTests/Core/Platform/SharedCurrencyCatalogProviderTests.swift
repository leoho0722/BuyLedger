//
//  SharedCurrencyCatalogProviderTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import Foundation
import Testing

@testable import BuyLedger

/// `SharedCurrencyCatalogProvider` 讀取與刷新幣別清單的單元測試
@Suite(.timeLimit(.hangLimit))
struct SharedCurrencyCatalogProviderTests {

    // MARK: - Properties

    /// 底層錯誤的建立方式
    private let errors = TestErrors()

    /// 驗證快取的代碼依服務回傳的順序交出
    ///
    /// - Throws: 讀取快取失敗時丟出錯誤
    @Test("快取的幣別代碼依服務順序交出")
    func cachedCodes_有快取_依序交出代碼() async throws {
        // Given
        let records = EventLog()
        let provider = makeProvider(records: records) {
            () throws(CurrencyMetadataServiceError) in
            [.jpy, .twd]
        }

        // When
        let codes = try await provider.cachedCodes()

        // Then
        #expect(codes == ["JPY", "TWD"])
        #expect(records.events == [])
    }

    /// 驗證讀取快取失敗時記錄下來，並交出空清單
    ///
    /// - Throws: 讀取快取失敗時丟出錯誤
    @Test("讀取快取失敗時記錄並交出空清單")
    func cachedCodes_讀取失敗_記錄後交出空清單() async throws {
        // Given
        let records = EventLog()
        let provider = makeProvider(records: records) {
            () throws(CurrencyMetadataServiceError) in
            throw .persistence(
                .storage(.fetchFailed(underlying: errors.makeUnderlyingError(message: "毀損")))
            )
        }

        // When
        let codes = try await provider.cachedCodes()

        // Then
        #expect(codes == [])
        #expect(records.events.count == 1)
    }

    /// 驗證服務實際更新時交回「已刷新」，快取仍有效時交回「仍有效」，存活時間換成秒數傳給服務
    ///
    /// - Throws: 刷新失敗時丟出錯誤
    @Test("刷新成功時分辨已刷新與仍有效", arguments: [true, false])
    func refreshIfStale_服務回報結果_交回對應的狀態(isRefreshed: Bool) async throws {
        // Given
        let requested = LockedValue<[TimeInterval]>([])
        let provider = makeProvider(records: EventLog()) {
            () throws(CurrencyMetadataServiceError) in
            []
        } refreshIfStale: { ttl throws(CurrencyMetadataServiceError) in
            requested.withValue { $0.append(ttl) }
            return isRefreshed
        }

        // When
        let result = try await provider.refreshIfStale(maxAgeSeconds: 86_400)

        // Then
        #expect(label(of: result) == (isRefreshed ? "refreshed" : "stillFresh"))
        #expect(requested.value == [86_400])
    }

    /// 驗證遠端失敗時帶出同一類網路失敗
    ///
    /// - Parameter testCase: 底層錯誤與預期的類別
    /// - Throws: 刷新失敗時丟出錯誤
    @Test("遠端失敗時帶出對應的網路失敗類別", arguments: NetworkFailureTestSupport().makeCases())
    func refreshIfStale_遠端失敗_交回網路失敗(testCase: NetworkFailureTestSupport.Case) async throws {
        // Given
        let provider = makeProvider(records: EventLog()) {
            () throws(CurrencyMetadataServiceError) in
            []
        } refreshIfStale: { _ throws(CurrencyMetadataServiceError) in
            throw .api(testCase.error)
        }

        // When
        let result = try await provider.refreshIfStale(maxAgeSeconds: 0)

        // Then
        #expect(label(of: result) == "network:\(testCase.label)")
    }

    /// 驗證空清單與儲存失敗分別交回自己的結果
    ///
    /// - Throws: 刷新失敗時丟出錯誤
    @Test("空清單與儲存失敗分開回報")
    func refreshIfStale_本機失敗_分辨空清單與儲存失敗() async throws {
        // Given
        let emptyProvider = makeProvider(records: EventLog()) {
            () throws(CurrencyMetadataServiceError) in
            []
        } refreshIfStale: { _ throws(CurrencyMetadataServiceError) in
            throw .persistence(.emptyCodeList)
        }
        let storageProvider = makeProvider(records: EventLog()) {
            () throws(CurrencyMetadataServiceError) in
            []
        } refreshIfStale: { _ throws(CurrencyMetadataServiceError) in
            throw .persistence(
                .storage(.saveFailed(underlying: errors.makeUnderlyingError(message: "寫入")))
            )
        }

        // When
        let empty = try await emptyProvider.refreshIfStale(maxAgeSeconds: 0)
        let storage = try await storageProvider.refreshIfStale(maxAgeSeconds: 0)

        // Then
        #expect(label(of: empty) == "emptyResponse")
        #expect(label(of: storage) == "storageFailed")
    }

    /// 驗證讀取快取時呼叫端取消，立刻返回取消錯誤而不是空清單
    @Test("讀取快取時取消，立刻返回取消錯誤")
    func cachedCodes_呼叫端取消_丟出取消錯誤() async {
        // Given
        let started = Signal()
        let records = EventLog()
        let provider = KotlinReference(
            makeProvider(records: records) { () throws(CurrencyMetadataServiceError) in
                started.send()
                try? await Signal().sleepUntilCancelled()  // 只等取消，結束原因不需要
                throw .api(.invalidKey)
            }
        )
        let task = Task { _ = try await provider.object.cachedCodes() }
        await started.wait()

        // When
        task.cancel()

        // Then
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(records.events == [])
    }

    /// 驗證刷新時呼叫端取消，立刻返回取消錯誤而不是失敗結果
    @Test("刷新時取消，立刻返回取消錯誤")
    func refreshIfStale_呼叫端取消_丟出取消錯誤() async {
        // Given
        let started = Signal()
        let provider = KotlinReference(
            makeProvider(records: EventLog()) { () throws(CurrencyMetadataServiceError) in
                []
            } refreshIfStale: { _ throws(CurrencyMetadataServiceError) in
                started.send()
                try? await Signal().sleepUntilCancelled()  // 只等取消，結束原因不需要
                throw .api(.invalidKey)
            }
        )
        let task = Task { _ = try await provider.object.refreshIfStale(maxAgeSeconds: 0) }
        await started.wait()

        // When
        task.cancel()

        // Then
        await #expect(throws: CancellationError.self) { try await task.value }
    }

    /// 驗證建立能力時不取用幣別主檔服務
    @Test("建立時不取用幣別主檔服務")
    func init_建立能力_不取用服務() {
        // Given
        let accessCount = LockedValue(0)

        // When
        _ = SharedCurrencyCatalogProvider(makeService: {
            accessCount.withValue { $0 += 1 }
            return CurrencyMetadataService(
                fetchCodes: { () throws(CurrencyMetadataServiceError) in [] },
                refreshIfStale: { _ throws(CurrencyMetadataServiceError) in false }
            )
        })

        // Then
        #expect(accessCount.value == 0)
    }
}

// MARK: - Private Method

private extension SharedCurrencyCatalogProviderTests {

    /// 以指定的服務行為建立能力
    ///
    /// - Parameters:
    ///   - records: 收下讀取快取失敗紀錄的清單
    ///   - fetchCodes: 讀取快取的行為
    ///   - refreshIfStale: 刷新的行為
    /// - Returns: 包住替身服務的能力
    func makeProvider(
        records: EventLog,
        fetchCodes: @escaping CurrencyMetadataService.FetchCodes,
        refreshIfStale: @escaping CurrencyMetadataService.RefreshIfStale = {
            _ throws(CurrencyMetadataServiceError) in false
        }
    ) -> SharedCurrencyCatalogProvider {
        let service = CurrencyMetadataService(
            fetchCodes: fetchCodes,
            refreshIfStale: refreshIfStale
        )
        return SharedCurrencyCatalogProvider(
            makeService: { service },
            record: { records.append(String(describing: $0)) }
        )
    }

    /// 把刷新結果寫成可以比對的文字
    ///
    /// - Parameter result: 刷新結果
    /// - Returns: 結果名稱，網路失敗時附上類別
    func label(of result: any SharedCapabilities.CurrencyRefreshResult) -> String {
        switch result.sealedType() {
        case .refreshed:
            return "refreshed"

        case .stillFresh:
            return "stillFresh"

        case .networkFailed(let failed):
            return "network:\(NetworkFailureTestSupport().label(of: failed.value.failure))"

        case .emptyResponse:
            return "emptyResponse"

        case .storageFailed:
            return "storageFailed"
        }
    }
}
