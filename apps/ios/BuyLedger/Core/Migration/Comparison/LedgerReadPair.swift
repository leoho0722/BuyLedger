//
//  LedgerReadPair.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 兩個資料庫的讀取操作，用來在切換之前比較兩邊的讀取結果；直接讀各自的資料庫
struct LedgerReadPair<Reads: Sendable>: Sendable {

    // MARK: - Properties

    /// SwiftData 的讀取操作
    let legacy: Reads

    /// 共用資料庫的讀取操作
    let shared: Reads
}

// MARK: - Internal Method

extension LedgerReadPair {

    /// 建立一個先讀 SwiftData、再讀共用資料庫並比較的探針
    ///
    /// - Parameters:
    ///   - operationName: 寫進問題紀錄的操作名稱
    ///   - describe: 把讀出的內容攤平成可以比較的欄位
    ///   - operation: 以收到的讀取操作讀取
    /// - Returns: 讀取探針
    func readProbe<Value: Sendable>(
        _ operationName: String,
        describing describe: @escaping @Sendable (Value) -> ReturnedContent,
        _ operation: @escaping @Sendable (Reads) async throws(PersistenceError) -> Value
    ) -> LedgerReadProbe {
        LedgerReadProbe(operationName: operationName) {
            [self] () async throws(PersistenceError) in
            let legacyContent = describe(try await operation(legacy))
            return {
                await compare(legacyContent, describing: describe, operation)
            }
        }
    }
}

// MARK: - Private Method

private extension LedgerReadPair {

    /// 讀共用資料庫一次，和 SwiftData 的結果比較
    ///
    /// - Parameters:
    ///   - legacyContent: SwiftData 的結果
    ///   - describe: 把回傳內容攤平成可以比較的欄位
    ///   - operation: 在共用資料庫執行的讀取
    /// - Returns: 相同、不同或不明；讀取失敗算不同，比較的是失敗的代碼
    func compare<Value, Failure: ResultCodeReporting>(
        _ legacyContent: ReturnedContent,
        describing describe: (Value) -> ReturnedContent,
        _ operation: (Reads) async throws(Failure) -> Value
    ) async -> LedgerReadOutcome {
        let sharedContent: ReturnedContent
        do throws(Failure) {
            sharedContent = describe(try await operation(shared))
        } catch {
            guard !error.isOutcomeUnknown else {
                return .unknown
            }
            sharedContent = ReturnedContent(resultCode: error.resultCode)
        }
        return legacyContent.difference(from: sharedContent).map { .different($0) } ?? .same
    }
}
