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
                let outcome: MirroredWriteOutcome
                do throws(Failure) {
                    let secondaryValue = try await operation(secondary)
                    outcome = Self.compare(describe(value), with: describe(secondaryValue))
                } catch {
                    outcome = error.isOutcomeUnknown
                        ? .unknown
                        : Self.compare(
                            describe(value),
                            with: ReturnedContent(resultCode: error.resultCode)
                        )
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
}

// MARK: - Private Method

private extension MirroredPair {

    /// 比較兩邊的結果
    ///
    /// - Parameters:
    ///   - primaryContent: 主要來源的結果
    ///   - secondaryContent: 第二個資料庫的結果
    /// - Returns: 相同或不同
    static func compare(
        _ primaryContent: ReturnedContent,
        with secondaryContent: ReturnedContent
    ) -> MirroredWriteOutcome {
        primaryContent.difference(from: secondaryContent).map { .different($0) } ?? .same
    }
}
