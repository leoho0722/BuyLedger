//
//  Signal.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

/// 等待事情發生的訊號
struct Signal: Sendable {

    /// 事情發生時結束的串流
    private let stream: AsyncStream<Never>

    /// 結束串流的物件
    private let continuation: AsyncStream<Never>.Continuation

    /// 建立還沒送出的訊號
    init() {
        (stream, continuation) = AsyncStream.makeStream()
    }

    /// 送出訊號
    func send() {
        continuation.finish()
    }

    /// 等到訊號送出
    func wait() async {
        for await _ in stream {}
    }

    /// 一直等到所在的工作被取消，並送出訊號
    ///
    /// - Throws: `CancellationError`
    func sleepUntilCancelled() async throws {
        defer { send() }
        while true {
            try await Task.sleep(for: .seconds(3_600))
        }
    }
}
