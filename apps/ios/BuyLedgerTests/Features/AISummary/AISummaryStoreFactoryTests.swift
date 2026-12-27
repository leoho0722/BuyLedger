//
//  AISummaryStoreFactoryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Observation
import Testing

@testable import BuyLedger

/// `AISummaryStoreFactory` 的單元測試，涵蓋建立的 handle、使用的憑證、關閉時取消請求與 Preview 的固定資料
///
/// - Note: 文字沒有到達預期的值時等待不會結束，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.hangLimit))
struct AISummaryStoreFactoryTests {

    // spectra-scenario: ai-order-summary / The summary sheet passes the configured provider and model
    // spectra-scenario: ai-order-summary / Streaming renders incrementally
    /// 驗證建立 Store 就以要求的指令、供應商與模型開始產生，收到的文字陸續到達畫面
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("建立後立即以要求的內容產生摘要，文字陸續到達畫面")
    func make_串流送出兩段文字_請求內容正確且文字到達畫面() async throws {
        // Given
        let requests = LockedValue<[AISummaryStoreFactory.Request]>([])
        let chunks = AsyncThrowingStream<String, any Error>.makeStream()
        let request = makeRequest()
        try await withEnvironment(
            streamSummary: { prompt, provider, model, _ in
                requests.withValue {
                    $0.append(
                        AISummaryStoreFactory.Request(
                            prompt: prompt,
                            providerID: provider.rawValue,
                            chosenModel: model
                        )
                    )
                }
                return chunks.stream
            }
        ) { environment in
            // When
            let handle = AISummaryStoreFactory.live(environment: environment).make(request)
            let observation = Task { await handle.host.observe {} }
            defer { observation.cancel() }

            // Then
            #expect(handle.host.viewState == AISummaryViewState(summaryText: "", phase: .streaming))
            chunks.continuation.yield("第一段")
            await waitForText("第一段", on: handle.host)
            chunks.continuation.yield("第二段")
            await waitForText("第一段第二段", on: handle.host)
            #expect(handle.host.viewState.phase == .streaming)
            #expect(requests.value == [request])
            #expect(handle.close() == [])
        }
    }

    // spectra-scenario: api-key-handling / A saved key is used for the summary
    // spectra-scenario: api-key-handling / Clearing the saved key returns to the issued credential
    /// 驗證存過自己的金鑰時以 API Key 送出，清除後以後端發放的短效 token 送出
    ///
    /// - Throws: 清除金鑰、建立或關閉共用物件失敗時丟出錯誤
    @Test("存過自己的金鑰時使用它，清除後使用後端發放的憑證")
    func make_存過再清除自己的金鑰_依序使用自己的與發放的() async throws {
        // Given
        let credentials = LockedValue<[AISummaryCredential]>([])
        let ownKeys = MockCredentialStore(credentials: ["anthropic": "test-own-key"])
        try await withEnvironment(
            streamSummary: { _, _, _, credential in
                credentials.withValue { $0.append(credential) }
                return AsyncThrowingStream { continuation in
                    continuation.yield("第一段")
                    continuation.finish()
                }
            },
            ownKeys: ownKeys
        ) { environment in
            // When
            for _ in 0..<2 {
                let handle = AISummaryStoreFactory.live(environment: environment)
                    .make(makeRequest())
                let observation = Task { await handle.host.observe {} }
                await waitForText("第一段", on: handle.host)
                observation.cancel()
                #expect(handle.close() == [])
                try await ownKeys.deleteCredential(for: "anthropic")
            }

            // Then
            // 印出憑證時只有種類，逐一比對內容
            #expect(credentials.value.first == .apiKey("test-own-key"))
            #expect(credentials.value.last == .accessToken("stub-credential"))
            #expect(credentials.value.count == 2)
        }
    }

    // spectra-scenario: ai-order-summary / Cancel by dismissing the sheet
    /// 驗證關閉 handle 會取消還在進行的請求，已收到的文字保留
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("產生中關閉 handle 會取消請求")
    func close_還在產生_取消請求() async throws {
        // Given
        let terminated = Signal()
        try await withEnvironment(
            streamSummary: { _, _, _, _ in
                AsyncThrowingStream { continuation in
                    continuation.onTermination = { _ in terminated.send() }
                    continuation.yield("第一段")
                }
            }
        ) { environment in
            let handle = AISummaryStoreFactory.live(environment: environment).make(makeRequest())
            let observation = Task { await handle.host.observe {} }
            defer { observation.cancel() }
            await waitForText("第一段", on: handle.host)

            // When
            let outputs = handle.close()

            // Then
            await terminated.wait()
            #expect(outputs == [])
            #expect(handle.host.viewState.summaryText == "第一段")
        }
    }

    /// 驗證經宿主送出關閉的意圖後，handle 交出一次關閉要求
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("點關閉後 handle 交出一次關閉要求")
    func send_點關閉_交出關閉要求() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = AISummaryStoreFactory.live(environment: environment).make(makeRequest())
            var outputs: [AISummaryViewOutput] = []

            // When
            handle.host.send(SharedPresentation.aisummary.AiSummaryIntent.CloseTapped.shared)
            handle.deliverOutputs {
                outputs.append($0)
            }

            // Then
            #expect(outputs == [.closeRequested])
            #expect(handle.close() == [])
        }
    }

    /// 驗證 Preview 的 handle 顯示固定的摘要，送出意圖不產生輸出
    @Test("Preview 的 handle 顯示固定摘要而且沒有輸出")
    func previewValue_固定資料_送出意圖沒有輸出() {
        // Given
        let handle = AISummaryStoreFactory.previewValue.make(makeRequest())

        // When
        handle.host.send(SharedPresentation.aisummary.AiSummaryIntent.CloseTapped.shared)

        // Then
        #expect(handle.host.viewState == AISummaryViewState.sample)
        #expect(handle.close() == [])
    }
}

// MARK: - Private Method

private extension AISummaryStoreFactoryTests {

    /// 建立固定內容的摘要要求
    ///
    /// - Returns: 摘要要求
    func makeRequest() -> AISummaryStoreFactory.Request {
        AISummaryStoreFactory.Request(
            prompt: "整理訂單",
            providerID: "anthropic",
            chosenModel: "claude-haiku-5-5"
        )
    }

    /// 建立以指定串流產生摘要的共用物件後執行測試，結束時關閉並刪除暫存目錄
    ///
    /// - Parameters:
    ///   - streamSummary: AI 服務的串流行為
    ///   - ownKeys: 保存使用者自己的金鑰的安全儲存，預設沒有存過
    ///   - body: 使用共用物件的測試
    /// - Throws: 建立暫存目錄、`body`、關閉共用物件或刪除目錄失敗時丟出錯誤
    func withEnvironment(
        streamSummary: @escaping AISummaryService.StreamSummary,
        ownKeys: MockCredentialStore = MockCredentialStore(),
        _ body: (KotlinReference<SharedEnvironment>) async throws -> Void
    ) async throws {
        let directory = try TemporaryLedgerDirectory()
        let service = AISummaryService(streamSummary: streamSummary)
        let environment = KotlinReference(
            makeSharedEnvironment(
                configuration: directory.configuration(),
                bindings: SharedLedgerTestSupport.makeBindings(
                    aiSummary: IosAiSummaryBindings(
                        generator: SharedAiSummaryGenerator { service },
                        userCredentials: SharedSecureCredentialStorage(makeStore: { ownKeys })
                    )
                )
            )
        )
        try await body(environment)
        try await environment.object.close()
        try directory.remove()
    }

    /// 等到畫面顯示指定的摘要文字
    ///
    /// - Parameters:
    ///   - text: 預期的摘要文字
    ///   - host: 摘要的宿主，已經開始訂閱
    func waitForText(
        _ text: String,
        on host: SharedStoreHost<
            AISummaryViewState,
            any SharedPresentation.aisummary.AiSummaryIntent,
            AISummaryViewOutput
        >
    ) async {
        let viewStates = Observations { host.viewState }
        for await viewState in viewStates where viewState.summaryText == text {
            return
        }
    }
}
