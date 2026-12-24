//
//  MirroredPair.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 讓同一個寫入先後在兩個資料庫的 Service 執行，並比較兩邊的結果
struct MirroredPair<Service: Sendable>: Sendable {

    // MARK: - Properties

    /// 主要來源的 Service
    let primary: Service

    /// 第二個資料庫的 Service
    let secondary: Service

    /// 依序執行寫入並記錄結果
    let mirroring: LedgerMirroring
}

// MARK: - Internal Method

extension MirroredPair {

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
        try await mirroring.coordinator.write(
            primary: { [primary] () async throws(Failure) -> Value in
                try await operation(primary)
            },
            secondary: { [secondary, mirroring] value in
                let outcome = await Self.compare(describe(value), describing: describe) {
                    () async throws(Failure) -> Value in
                    try await operation(secondary)
                }
                await mirroring.recordWrite(operationName, outcome)
                return outcome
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
            [primary, secondary] () async throws(PersistenceError) in
            let content = describe(try await operation(primary))
            return {
                await Self.compare(content, describing: describe) {
                    () async throws(PersistenceError) -> Value in
                    try await operation(secondary)
                }
            }
        }
    }
}

// MARK: - Private Method

private extension MirroredPair {

    /// 在第二個資料庫執行一次操作，和主要來源的結果比較
    ///
    /// - Parameters:
    ///   - primaryContent: 主要來源的結果
    ///   - describe: 把回傳內容攤平成可以比較的欄位
    ///   - operation: 在第二個資料庫執行的操作
    /// - Returns: 相同、不同或不明；操作失敗算不同，比較的是失敗的代碼
    static func compare<Value, Failure: MirroredOperationError>(
        _ primaryContent: ReturnedContent,
        describing describe: (Value) -> ReturnedContent,
        _ operation: () async throws(Failure) -> Value
    ) async -> MirroredWriteOutcome {
        let secondaryContent: ReturnedContent
        do throws(Failure) {
            secondaryContent = describe(try await operation())
        } catch {
            guard !error.isOutcomeUnknown else {
                return .unknown
            }
            secondaryContent = ReturnedContent(resultCode: error.resultCode)
        }
        return primaryContent.difference(from: secondaryContent).map { .different($0) } ?? .same
    }
}
