//
//  SharedLookupReader.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedData

/// 讀取共用資料庫的主檔，只用在資料遷移的比對
struct SharedLookupReader: Sendable {

    // MARK: - Properties

    /// 共用模組的主檔讀寫
    private let ledger: KotlinReference<SharedData.LookupLedger>

    // MARK: - Init

    /// 以共用模組的物件建立
    ///
    /// - Parameter environment: 共用模組的物件
    init(environment: KotlinReference<SharedEnvironment>) {
        ledger = KotlinReference(environment.object.lookupLedger())
    }
}

// MARK: - Internal Method

extension SharedLookupReader {

    /// 讀取完整目錄，順序和 SwiftData 相同
    ///
    /// - Returns: 目錄與讀取失敗的種類，失敗的種類在目錄內是空清單
    func fetchCatalog() async -> LookupCatalogReadResult {
        do throws(SharedLedgerError) {
            let read = try await SharedLedgerError.mapCall {
                try await ledger.object.fetchCatalog()
            }
            return SharedLookupConverter().decode(read)
        } catch {
            return LookupCatalogReadResult(
                catalog: LookupCatalog(),
                failedKinds: Set(LookupCatalogKind.allCases)
            )
        }
    }

    /// 計算使用指定付款方式的訂單數
    ///
    /// - Parameter paymentMethod: 付款方式名稱
    /// - Returns: 訂單數
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying: SharedLedgerError)`
    func countOrders(paymentMethod: String) async throws(PersistenceError) -> Int {
        do throws(SharedLedgerError) {
            let result = try await SharedLedgerError.mapCall {
                try await ledger.object.countOrders(paymentMethod: paymentMethod)
            }
            switch result.sealedType() {
            case .counted(let result):
                return Int(result.value.count)

            case .failed(let result):
                throw SharedLedgerError(result.value.failure)
            }
        } catch {
            throw .fetchFailed(underlying: error)
        }
    }
}
