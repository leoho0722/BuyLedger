//
//  SharedAISummaryGeneratorTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import Testing

@testable import BuyLedger

/// `SharedAISummaryGenerator` 轉送摘要片段與失敗類別的單元測試
@Suite(.timeLimit(.hangLimit))
struct SharedAISummaryGeneratorTests {

    /// 驗證片段依序送出後回報完成，指令、供應商、模型與憑證原樣交給服務，憑證的種類也相同
    ///
    /// - Parameter expected: 服務應該收到的憑證
    /// - Throws: 產生摘要失敗時丟出錯誤
    @Test(
        "片段依序送出後回報完成，請求原樣交給服務",
        arguments: [
            AISummaryCredential.accessToken("fake-credential"),
            AISummaryCredential.apiKey("fake-credential"),
        ]
    )
    func generate_串流完成_依序送出片段(expected: AISummaryCredential) async throws {
        // Given
        let type: SharedCapabilities.AICredentialType
        switch expected {
        case .accessToken:
            type = .ACCESS_TOKEN

        case .apiKey:
            type = .API_KEY
        }
        let requested = LockedValue<[String]>([])
        let credentials = LockedValue<[AISummaryCredential]>([])
        let generator = makeGenerator { prompt, provider, model, credential in
            requested.withValue { $0 = [prompt, provider.rawValue, model] }
            credentials.withValue { $0.append(credential) }
            return AsyncThrowingStream { continuation in
                continuation.yield("本週")
                continuation.yield("共 3 筆")
                continuation.finish()
            }
        }
        let emitter = RecordingAISummaryEmitter()

        // When
        let result = try await generator.generate(
            request: makeRequest(type: type),
            emitter: emitter
        )

        // Then
        #expect(label(of: result) == "completed")
        #expect(emitter.received == ["本週", "共 3 筆"])
        #expect(requested.value == ["整理訂單", "anthropic", "claude-haiku-5-5"])
        #expect(credentials.value == [expected])
    }

    /// 驗證每一種 `APIError` 都交回自己的類別，失敗前的片段照樣送出
    ///
    /// - Parameter testCase: 底層錯誤與預期的類別
    /// - Throws: 產生摘要失敗時丟出錯誤
    @Test("每一種 APIError 交回對應的失敗類別", arguments: NetworkFailureTestSupport().makeCases())
    func generate_串流失敗_交回對應的類別(testCase: NetworkFailureTestSupport.Case) async throws {
        // Given
        let generator = makeGenerator { _, _, _, _ in
            AsyncThrowingStream { continuation in
                continuation.yield("本週")
                continuation.finish(throwing: testCase.error)
            }
        }
        let emitter = RecordingAISummaryEmitter()

        // When
        let result = try await generator.generate(request: makeRequest(), emitter: emitter)

        // Then
        #expect(label(of: result) == "failed:\(testCase.label)")
        #expect(emitter.received == ["本週"])
    }

    /// 驗證不屬於 `APIError` 的錯誤交回無法分類的失敗
    ///
    /// - Throws: 產生摘要失敗時丟出錯誤
    @Test("其他錯誤交回無法分類的失敗")
    func generate_其他錯誤_交回無法分類的失敗() async throws {
        // Given
        let generator = makeGenerator { _, _, _, _ in
            AsyncThrowingStream { continuation in
                continuation.finish(
                    throwing: TestErrors().makeUnderlyingError(message: "未分類")
                )
            }
        }

        // When
        let result = try await generator.generate(
            request: makeRequest(),
            emitter: RecordingAISummaryEmitter()
        )

        // Then
        #expect(label(of: result) == "failed:unclassified")
    }

    /// 驗證認不得的供應商代碼交回無法分類的失敗，而且不取用服務
    ///
    /// - Throws: 產生摘要失敗時丟出錯誤
    @Test("認不得的供應商交回無法分類的失敗，不取用服務")
    func generate_認不得的供應商_交回無法分類的失敗() async throws {
        // Given
        let accessCount = LockedValue(0)
        let generator = SharedAISummaryGenerator {
            accessCount.withValue { $0 += 1 }
            return AISummaryService.unset
        }

        // When
        let result = try await generator.generate(
            request: makeRequest(providerId: "unknown"),
            emitter: RecordingAISummaryEmitter()
        )

        // Then
        #expect(label(of: result) == "failed:unclassified")
        #expect(accessCount.value == 0)
    }

    // spectra-scenario: shared-presentation-store / Cancelling an AI summary
    /// 驗證呼叫端取消時立刻返回取消錯誤、結束底層串流，不把中斷的內容當成完成
    @Test("取消後停止串流並返回取消錯誤")
    func generate_呼叫端取消_停止串流() async {
        // Given
        let terminated = Signal()
        let generator = KotlinReference(
            makeGenerator { _, _, _, _ in
                AsyncThrowingStream { continuation in
                    continuation.onTermination = { _ in terminated.send() }
                    continuation.yield("本週")
                }
            }
        )
        let emitter = KotlinReference(RecordingAISummaryEmitter())
        let task = Task {
            _ = try await generator.object.generate(
                request: makeRequest(),
                emitter: emitter.object
            )
        }
        await emitter.object.firstChunk.wait()

        // When
        task.cancel()

        // Then
        await #expect(throws: CancellationError.self) { try await task.value }
        await terminated.wait()
        #expect(emitter.object.received == ["本週"])
    }

    /// 驗證平台固定回報可以產生摘要
    @Test("固定回報可以產生摘要")
    func isAvailable_沒有憑證_回傳true() {
        // Given
        let generator = makeGenerator { _, _, _, _ in
            AsyncThrowingStream { $0.finish() }
        }

        // When
        let isAvailable = generator.isAvailable()

        // Then
        #expect(isAvailable)
    }

    /// 驗證建立能力時不取用 AI 摘要服務
    @Test("建立時不取用 AI 摘要服務")
    func init_建立能力_不取用服務() {
        // Given
        let accessCount = LockedValue(0)

        // When
        _ = SharedAISummaryGenerator {
            accessCount.withValue { $0 += 1 }
            return AISummaryService.unset
        }

        // Then
        #expect(accessCount.value == 0)
    }
}

// MARK: - Private Method

private extension SharedAISummaryGeneratorTests {

    /// 以指定的串流行為建立能力
    ///
    /// - Parameter streamSummary: 串流的行為
    /// - Returns: 包住替身服務的能力
    func makeGenerator(
        streamSummary: @escaping AISummaryService.StreamSummary
    ) -> SharedAISummaryGenerator {
        let service = AISummaryService(streamSummary: streamSummary)
        return SharedAISummaryGenerator { service }
    }

    /// 建立固定內容的摘要請求
    ///
    /// - Parameters:
    ///   - providerId: 供應商代碼
    ///   - type: 憑證的種類
    /// - Returns: 摘要請求
    func makeRequest(
        providerId: String = "anthropic",
        type: SharedCapabilities.AICredentialType = .ACCESS_TOKEN
    ) -> SharedCapabilities.AISummaryRequest {
        SharedCapabilities.AISummaryRequest(
            prompt: "整理訂單",
            providerId: providerId,
            model: "claude-haiku-5-5",
            credential: SharedCapabilities.AICredential(
                type: type,
                secret: SharedCapabilities.SecretText(value: "fake-credential")
            )
        )
    }

    /// 把摘要結果寫成可以比對的文字
    ///
    /// - Parameter result: 摘要結果
    /// - Returns: 結果名稱，失敗時附上類別
    func label(of result: any SharedCapabilities.AISummaryResult) -> String {
        switch result.sealedType() {
        case .completed:
            return "completed"

        case .failed(let failed):
            return "failed:\(NetworkFailureTestSupport().label(of: failed.value.failure))"
        }
    }
}
