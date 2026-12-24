//
//  MirroredPair.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 讀寫都用主要來源的 Service，並可以比較兩個資料庫的讀取結果
struct MirroredPair<Service: Sendable>: Sendable {

    // MARK: - Properties

    /// SwiftData 的 Service
    let legacy: Service

    /// 共用資料庫的 Service
    let shared: Service

    /// 決定主要來源的方式
    let mirroring: LedgerMirroring
}

// MARK: - Internal Method

extension MirroredPair {

    /// 以目前的主要來源讀取
    ///
    /// - Parameter operation: 以收到的 Service 讀取
    /// - Returns: 讀出的內容
    /// - Throws: 讀取的錯誤
    func read<Value, Failure: Error>(
        _ operation: (Service) async throws(Failure) -> Value
    ) async throws(Failure) -> Value {
        try await operation(service(of: mirroring.coordinator.primaryStore))
    }

    /// 在主要來源執行一次寫入
    ///
    /// 以共用資料庫為主時，由寫入器的掛勾在 SwiftData 重做；以 SwiftData 為主時不寫共用資料庫，下次啟動重新匯入
    ///
    /// - Parameter operation: 以收到的 Service 執行寫入
    /// - Returns: 寫入回傳的內容
    /// - Throws: 寫入的錯誤
    func write<Value: Sendable, Failure: MirroredOperationError>(
        _ operation: @escaping @Sendable (Service) async throws(Failure) -> Value
    ) async throws(Failure) -> Value {
        switch mirroring.coordinator.primaryStore {
        case .shared:
            return try await operation(shared)

        case .swiftData:
            return try await mirroring.coordinator.writeLegacyOnly {
                [legacy] () async throws(Failure) -> Value in
                try await operation(legacy)
            }
        }
    }

    /// 建立一個以兩邊各讀一次並比較的探針
    ///
    /// - Parameters:
    ///   - operationName: 寫進問題紀錄的操作名稱
    ///   - describe: 把讀出的內容攤平成可以比較的欄位
    ///   - operation: 以收到的 Service 讀取
    /// - Returns: 讀取探針
    func readProbe<Value: Sendable>(
        _ operationName: String,
        describing describe: @escaping @Sendable (Value) -> ReturnedContent,
        _ operation: @escaping @Sendable (Service) async throws(PersistenceError) -> Value
    ) -> LedgerReadProbe {
        LedgerReadProbe(operationName: operationName) {
            [self] () async throws(PersistenceError) in
            let primaryStore = mirroring.coordinator.primaryStore
            let content = describe(try await operation(service(of: primaryStore)))
            return {
                await compare(content, of: primaryStore, describing: describe, operation)
            }
        }
    }
}

// MARK: - Private Method

private extension MirroredPair {

    /// 取得指定資料庫的 Service
    ///
    /// - Parameter store: 要使用的資料庫
    /// - Returns: 讀寫這個資料庫的 Service
    func service(of store: MigrationPrimaryStore) -> Service {
        switch store {
        case .swiftData:
            return legacy

        case .shared:
            return shared
        }
    }

    /// 在第二個資料庫讀取一次，和主要來源的結果比較
    ///
    /// - Parameters:
    ///   - primaryContent: 主要來源的結果
    ///   - primaryStore: 作為主要來源的資料庫，另一個就是第二個資料庫
    ///   - describe: 把回傳內容攤平成可以比較的欄位
    ///   - operation: 在第二個資料庫執行的讀取
    /// - Returns: 相同、不同或不明；讀取失敗算不同，比較的是失敗的代碼
    func compare<Value, Failure: MirroredOperationError>(
        _ primaryContent: ReturnedContent,
        of primaryStore: MigrationPrimaryStore,
        describing describe: (Value) -> ReturnedContent,
        _ operation: (Service) async throws(Failure) -> Value
    ) async -> MirroredWriteOutcome {
        let secondary = primaryStore == .swiftData ? shared : legacy
        let secondaryContent: ReturnedContent
        do throws(Failure) {
            secondaryContent = describe(try await operation(secondary))
        } catch {
            guard !error.isOutcomeUnknown else {
                return .unknown
            }
            secondaryContent = ReturnedContent(resultCode: error.resultCode)
        }

        // 問題紀錄固定先寫 SwiftData 的結果，不隨主要來源改變
        let legacyContent = primaryStore == .swiftData ? primaryContent : secondaryContent
        let sharedContent = primaryStore == .swiftData ? secondaryContent : primaryContent
        return legacyContent.difference(from: sharedContent).map { .different($0) } ?? .same
    }
}
