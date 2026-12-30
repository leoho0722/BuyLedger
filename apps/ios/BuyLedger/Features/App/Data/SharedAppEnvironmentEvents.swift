//
//  SharedAppEnvironmentEvents.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import Foundation
import KotlinRuntime

/// 把回到前景與重大時間變更回報給共用程式碼
final class SharedAppEnvironmentEvents: KotlinBase, SharedCapabilities.AppEnvironmentEvents {

    // MARK: - Properties

    /// 訂閱回到前景
    private let makeForegroundEvents: MakeEvents

    /// 訂閱重大時間變更
    private let makeSignificantTimeChanges: MakeEvents

    // MARK: - Init

    /// 指定兩種事件的訂閱方式，建立時不訂閱
    ///
    /// - Parameters:
    ///   - makeForegroundEvents: 開始觀察時訂閱回到前景
    ///   - makeSignificantTimeChanges: 開始觀察時訂閱重大時間變更
    init(
        makeForegroundEvents: @escaping MakeEvents,
        makeSignificantTimeChanges: @escaping MakeEvents
    ) {
        self.makeForegroundEvents = makeForegroundEvents
        self.makeSignificantTimeChanges = makeSignificantTimeChanges
        super.init()
    }

    // MARK: - Internal Method

    /// 持續回報環境變化，直到被取消或兩個來源都結束
    ///
    /// - Parameter emitter: 接收變化的物件
    /// - Throws: 呼叫端被取消時丟出 `CancellationError`
    func observe(emitter: any SharedCapabilities.AppEnvironmentEventEmitter) async throws {
        let foregroundEvents = makeForegroundEvents()
        let timeChanges = makeSignificantTimeChanges()
        let (changes, continuation) = AsyncStream.makeStream(of: Void.self)
        await withTaskGroup(of: Void.self) { group in
            group.addTask {
                await withTaskGroup(of: Void.self) { producers in
                    producers.addTask {
                        for await _ in foregroundEvents {
                            continuation.yield(())
                        }
                    }
                    producers.addTask {
                        for await _ in timeChanges {
                            continuation.yield(())
                        }
                    }
                }
                continuation.finish()
            }
            // `emitter` 不是 `Sendable`，只在這裡使用
            for await _ in changes {
                emitter.environmentChanged()
            }
            group.cancelAll()
        }
        try Task.checkCancellation()
    }
}

// MARK: - Nested Types

extension SharedAppEnvironmentEvents {

    /// 訂閱一種事件
    ///
    /// - Returns: 每次事件產生一個元素的串流
    typealias MakeEvents = @Sendable () -> AsyncStream<Void>
}
