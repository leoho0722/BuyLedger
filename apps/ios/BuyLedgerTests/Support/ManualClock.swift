//
//  ManualClock.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Synchronization

/// 時間由測試推進的時鐘，等待的工作在時間到了才繼續
final class ManualClock: Clock {

    // MARK: - Properties

    /// 每開始一次等待送出一次；走訪過的不會再出現，同時只能有一個走訪
    private let arrivals: AsyncStream<Void>

    /// 送出開始等待的通知
    private let arrivalContinuation: AsyncStream<Void>.Continuation

    /// 由鎖保護的狀態
    private let lockedState = Mutex(State())

    // MARK: - Init

    /// 建立停在起點的時鐘
    init() {
        (arrivals, arrivalContinuation) = AsyncStream.makeStream(of: Void.self)
    }
}

// MARK: - Nested Types

extension ManualClock {

    /// 時鐘的一個時刻，以離起點多久表示
    struct Instant: InstantProtocol {

        /// 離起點多久
        let offset: Swift.Duration

        /// 往後推進一段時間的時刻
        ///
        /// - Parameter duration: 推進的時間
        /// - Returns: 推進後的時刻
        func advanced(by duration: Swift.Duration) -> Instant {
            Instant(offset: offset + duration)
        }

        /// 到另一個時刻的時間
        ///
        /// - Parameter other: 另一個時刻
        /// - Returns: 兩個時刻相差的時間
        func duration(to other: Instant) -> Swift.Duration {
            other.offset - offset
        }

        /// 以離起點的時間比較先後
        ///
        /// - Parameters:
        ///   - lhs: 左側的時刻
        ///   - rhs: 右側的時刻
        /// - Returns: 左側是否較早
        static func < (lhs: Instant, rhs: Instant) -> Bool {
            lhs.offset < rhs.offset
        }
    }
}

private extension ManualClock {

    /// 由鎖保護的狀態
    struct State {

        /// 目前的時刻
        var now = Instant(offset: .zero)

        /// 還沒到期的等待
        var sleepers: [Sleeper] = []
    }

    /// 一次等待
    struct Sleeper {

        /// 到期的時刻
        let deadline: Instant

        /// 到期時送出
        let wakeUp: Signal
    }
}

// MARK: - Computed Properties

extension ManualClock {

    /// 目前的時刻
    var now: Instant {
        lockedState.withLock { $0.now }
    }

    /// 還沒到期的等待各自離現在多久，依開始等待的順序
    var pendingDelays: [Swift.Duration] {
        lockedState.withLock { state in
            state.sleepers.map { state.now.duration(to: $0.deadline) }
        }
    }

    /// 時鐘的最小間隔
    var minimumResolution: Swift.Duration {
        .zero
    }
}

// MARK: - Internal Method

extension ManualClock {

    /// 等到指定的時刻
    ///
    /// - Parameters:
    ///   - deadline: 到期的時刻
    ///   - tolerance: 可以延後的時間，這個時鐘不使用
    /// - Throws: 等待的工作被取消時丟出 `CancellationError`
    func sleep(until deadline: Instant, tolerance: Swift.Duration?) async throws {
        let wakeUp = Signal()
        let isDue = lockedState.withLock { state in
            guard deadline > state.now else {
                return true
            }
            state.sleepers.append(Sleeper(deadline: deadline, wakeUp: wakeUp))
            return false
        }
        arrivalContinuation.yield()
        if !isDue {
            await wakeUp.wait()
        }
        try Task.checkCancellation()
    }

    /// 等到有工作開始等待
    func waitForSleeper() async {
        for await _ in arrivals {
            return
        }
    }

    /// 推進時間，到期的等待都會繼續
    ///
    /// - Parameter duration: 推進的時間
    func advance(by duration: Swift.Duration) {
        let dueSleepers = lockedState.withLock { state in
            state.now = state.now.advanced(by: duration)
            let now = state.now
            let dueSleepers = state.sleepers.filter { $0.deadline <= now }
            state.sleepers.removeAll { $0.deadline <= now }
            return dueSleepers
        }
        for sleeper in dueSleepers {
            sleeper.wakeUp.send()
        }
    }
}
