//
//  MirroredPair.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 讓同一個寫入先後在兩個資料庫的 Service 執行，並比較兩邊的結果
struct MirroredPair<Service: Sendable>: Sendable {

    // MARK: - Properties

    /// SwiftData 的 Service
    let legacy: Service

    /// 共用資料庫的 Service
    let shared: Service

    /// 依序執行寫入並記錄結果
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

    /// 執行一次有回傳內容的寫入，呼叫端只會收到主要來源的結果
    ///
    /// - Parameters:
    ///   - operationName: 寫進問題紀錄的操作名稱
    ///   - describe: 把回傳內容攤平成可以比較的欄位
    ///   - operation: 以收到的 Service 執行寫入；兩邊執行同一個 closure，參數才一定相同
    /// - Returns: 主要來源回傳的內容
    /// - Throws: 主要來源的錯誤
    func write<Value: Sendable, Failure: MirroredOperationError>(
        _ operationName: String,
        describing describe: @escaping @Sendable (Value) -> ReturnedContent,
        _ operation: @escaping @Sendable (Service) async throws(Failure) -> Value
    ) async throws(Failure) -> Value {
        let primaryStore = mirroring.coordinator.primaryStore
        return try await mirroring.coordinator.write(
            primary: { [self] () async throws(Failure) -> Value in
                try await operation(service(of: primaryStore))
            },
            secondary: { [self] value in
                let outcome = await compare(
                    describe(value),
                    of: primaryStore,
                    describing: describe,
                    operation
                )
                await mirroring.recordWrite(operationName, outcome)
                return outcome
            },
            onUnknownOutcome: { [mirroring] in
                await mirroring.recordWrite(operationName, .unknown)
            }
        )
    }

    /// 執行一次沒有回傳內容的寫入
    ///
    /// - Parameters:
    ///   - operationName: 寫進問題紀錄的操作名稱
    ///   - operation: 以收到的 Service 執行寫入
    /// - Throws: 主要來源的錯誤
    func write<Failure: MirroredOperationError>(
        _ operationName: String,
        _ operation: @escaping @Sendable (Service) async throws(Failure) -> Void
    ) async throws(Failure) {
        try await write(operationName, describing: { _ in ReturnedContent() }, operation)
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

    /// 在第二個資料庫執行一次操作，和主要來源的結果比較
    ///
    /// - Parameters:
    ///   - primaryContent: 主要來源的結果
    ///   - primaryStore: 作為主要來源的資料庫，另一個就是第二個資料庫
    ///   - describe: 把回傳內容攤平成可以比較的欄位
    ///   - operation: 在第二個資料庫執行的操作
    /// - Returns: 相同、不同或不明；操作失敗算不同，比較的是失敗的代碼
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
