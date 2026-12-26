//
//  WriteGate.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

/// 讓寫入的替身停在途中，直到測試放行；只能有一個寫入等待
struct WriteGate: Sendable {

    // MARK: - Properties

    /// 放行時結束的串流
    private let releases: AsyncStream<Void>

    /// 結束串流的入口
    private let continuation: AsyncStream<Void>.Continuation

    // MARK: - Init

    /// 建立還沒放行的關卡
    init() {
        (releases, continuation) = AsyncStream.makeStream(of: Void.self)
    }

    // MARK: - Internal Method

    /// 等到測試放行
    func wait() async {
        for await _ in releases {}
    }

    /// 放行等待中的寫入；先放行再等待時不會停下
    func open() {
        continuation.finish()
    }
}
