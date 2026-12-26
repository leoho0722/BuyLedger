//
//  SharedWriteRunner.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 執行寫入共用資料庫的操作；呼叫端取消時照樣做完，讀不懂結果時先要求確認
struct SharedWriteRunner: Sendable {

    // MARK: - Properties

    /// 還沒結束的寫入，包含進入寫入器之前的準備，以及讀不懂結果之後的確認
    let pendingWrites: PendingWorkCounter

    /// 已經寫入，卻讀不懂結果時執行，之後才會確認兩個資料庫相同
    let onUnreadableResult: @Sendable () async -> Void
}

// MARK: - Internal Method

extension SharedWriteRunner {

    /// 執行一次寫入；呼叫端被取消時照樣做完，並收到真正的結果
    ///
    /// - Parameter operation: 寫入共用資料庫的操作，要包含暫存檔的建立與刪除
    /// - Returns: 操作的結果
    /// - Throws: 操作的錯誤
    func run<Value: Sendable, Failure: MirroredOperationError>(
        _ operation: @escaping @Sendable () async throws(Failure) -> Value
    ) async throws(Failure) -> Value {
        LedgerExclusiveWork.requireOutside("寫入帳本")
        pendingWrites.begin()
        // 另起 `Task` 不繼承取消：在已取消的 `Task` 呼叫 Kotlin 時，分不出有沒有寫入
        let task = Task { () async -> Result<Value, Failure> in
            defer { pendingWrites.end() }
            do throws(Failure) {
                return .success(try await operation())
            } catch {
                if error.isOutcomeUnknown {
                    await onUnreadableResult()
                }
                return .failure(error)
            }
        }
        return try await task.value.get()
    }

    /// 以目前保存的內容當基底寫入；寫入時內容又改變就重讀基底，再寫一次
    ///
    /// - Parameter attempt: 讀出基底後寫一次，基底和目前保存的內容不同時回傳 `nil`
    /// - Returns: 寫入的結果
    /// - Throws: `attempt` 的錯誤，或第二次仍然不同時丟出 `.outdatedContent`
    func writeWithLatestBase<Value>(
        _ attempt: () async throws(SharedLedgerError) -> Value?
    ) async throws(SharedLedgerError) -> Value {
        if let value = try await attempt() {
            return value
        }
        if let value = try await attempt() {
            return value
        }
        throw .outdatedContent
    }
}
