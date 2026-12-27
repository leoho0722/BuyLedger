//
//  AISummaryStorePerformanceTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Foundation
import XCTest

@testable import BuyLedger

/// AI 摘要連續收到大量片段時，宿主把共用狀態對映成畫面值的效能測試
///
/// - Note: 只記錄時間，不設門檻，執行方式見 `apps/ios/README.md`
@MainActor
final class AISummaryStorePerformanceTests: XCTestCase {

    // MARK: - Properties

    /// 送出的片段數
    private static let chunkCount = 500

    /// 每個片段的內容
    private static let chunk = "- **藍牙耳機** x3，單價 1,290 TWD\n"

    /// 驗證 500 個片段各對映一次，並記錄對映時間總和
    ///
    /// 等畫面值收到一個片段才送下一個；真實串流的片段較密集時對映會合併，次數只會更少
    ///
    /// - Throws: 建立或關閉共用物件、寫出結果失敗時丟出錯誤
    func testObserve_連續500個片段_記錄對映時間總和() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let chunks = AsyncThrowingStream<String, any Error>.makeStream()
        let service = AISummaryService(streamSummary: { _, _, _, _ in chunks.stream })
        let environment = KotlinReference(
            makeSharedEnvironment(
                configuration: directory.configuration(),
                bindings: SharedLedgerTestSupport.makeBindings(
                    aiSummary: IosAiSummaryBindings(
                        generator: SharedAiSummaryGenerator { service },
                        userCredentials: SharedSecureCredentialStorage(
                            makeStore: { MockCredentialStore() }
                        )
                    )
                )
            )
        )
        let mapping = TimedMapping()
        let handle = makeHandle(environment: environment, mapping: mapping)
        let observation = Task { await handle.host.observe {} }
        // 第一次對映在建立宿主時完成，不計入
        let initialCount = mapping.durations.count

        // When
        for index in 1...Self.chunkCount {
            chunks.continuation.yield(Self.chunk)
            await mapping.waitForLength(Self.chunk.utf8.count * index)
        }

        // Then
        let durations = Array(mapping.durations.dropFirst(initialCount))
        try record(durations)
        XCTAssertEqual(durations.count, Self.chunkCount)
        XCTAssertEqual(
            handle.host.viewState.summaryText,
            String(repeating: Self.chunk, count: Self.chunkCount)
        )
        XCTAssertEqual(handle.close(), [])
        observation.cancel()
        try await environment.object.close()
        try directory.remove()
    }
}

// MARK: - Nested Types

private extension AISummaryStorePerformanceTests {

    /// 印出的內容
    struct Report: Encodable {

        /// 量測的項目
        let label: String

        /// 對映的次數
        let mappingCount: Int

        /// 對映時間的總和，單位是毫秒
        let mappingTotal: Double

        /// 單次對映時間的最大值，單位是毫秒
        let mappingMax: Double
    }

    /// 記錄每次對映時間的包裝，對映交給畫面使用的實作
    @MainActor
    final class TimedMapping {

        /// 每次對映的時間，依對映順序
        private(set) var durations: [Duration] = []

        /// 計時用的時鐘，不受系統時間調整影響
        private let clock = ContinuousClock()

        /// 每次對映後摘要文字的 UTF-8 長度
        private let lengths: AsyncStream<Int>

        /// 送出 `lengths` 的物件
        private let continuation: AsyncStream<Int>.Continuation

        /// 建立還沒有對映過的包裝
        init() {
            (lengths, continuation) = AsyncStream.makeStream()
        }

        /// 對映一個狀態並記下時間
        ///
        /// - Parameter state: 共用模組的 AI 摘要狀態
        /// - Returns: 畫面要顯示的值
        func makeViewState(
            from state: SharedPresentation.aisummary.AiSummaryState
        ) -> AISummaryViewState {
            let start = clock.now
            let viewState = AISummaryViewState(state)
            durations.append(start.duration(to: clock.now))
            continuation.yield(viewState.summaryText.utf8.count)
            return viewState
        }

        /// 等到對映過指定長度的摘要文字
        ///
        /// - Parameter length: 摘要文字的 UTF-8 長度
        func waitForLength(_ length: Int) async {
            for await mapped in lengths where mapped >= length {
                return
            }
        }
    }
}

// MARK: - Private Method

private extension AISummaryStorePerformanceTests {

    /// 建立以 `mapping` 對映的摘要 handle，Store 建立時就開始產生摘要
    ///
    /// - Parameters:
    ///   - environment: 共用物件
    ///   - mapping: 記錄時間的對映
    /// - Returns: 摘要的 handle
    func makeHandle(
        environment: KotlinReference<SharedEnvironment>,
        mapping: TimedMapping
    ) -> AISummaryStoreFactory.Handle {
        let facade = environment.object.makeAiSummaryStore(
            prompt: "整理訂單",
            providerId: "anthropic",
            chosenModel: "claude-haiku-5-5"
        )
        return AISummaryStoreFactory.Handle(
            source: AISummaryStoreFactory.Source(
                state: facade.state,
                outputSequence: facade.outputSequence,
                currentState: { facade.currentState() },
                makeViewState: { mapping.makeViewState(from: $0) },
                send: { facade.send(intent: $0) },
                takeOutputs: { facade.takeOutputs().map { AISummaryViewOutput($0) } },
                close: { facade.close() }
            )
        )
    }

    /// 把結果印成測試紀錄裡的一行 JSON
    ///
    /// - Parameter durations: 每次對映的時間
    /// - Throws: 結果不能寫成 JSON 時丟出錯誤
    func record(_ durations: [Duration]) throws {
        let report = Report(
            label: "AI 摘要對映",
            mappingCount: durations.count,
            mappingTotal: milliseconds(durations.reduce(.zero, +)),
            mappingMax: milliseconds(durations.max() ?? .zero)
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let data = try encoder.encode(report)
        print("[Performance] \(String(decoding: data, as: UTF8.self))")
    }

    /// 換算成毫秒，留三位小數
    ///
    /// - Parameter duration: 要換算的時間
    /// - Returns: 毫秒
    func milliseconds(_ duration: Duration) -> Double {
        (duration / .microseconds(1)).rounded() / 1_000
    }
}
