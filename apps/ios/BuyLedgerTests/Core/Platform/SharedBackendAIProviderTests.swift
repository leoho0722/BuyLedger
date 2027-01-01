//
//  SharedBackendAIProviderTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import BuyLedgerSharedCapabilities
import Foundation
import Testing

@testable import BuyLedger

/// `SharedBackendAIProvider` 的單元測試，涵蓋請求內容、金鑰對、契約樣本與取消；由一次回應決定的結果由案例表涵蓋
@Suite(.timeLimit(.hangLimit))
struct SharedBackendAIProviderTests {

    // MARK: - Properties

    /// 網路失敗類別的說明文字
    private let failureSupport = NetworkFailureTestSupport()

    /// 驗證憑證請求的內容和契約樣本相同
    ///
    /// - Throws: 讀取樣本或取得憑證失敗時丟出錯誤
    @Test("憑證請求的內容和契約樣本相同")
    func issueCredential_樣本的金鑰對_請求內容和樣本相同() async throws {
        // Given
        let bodies = LockedValue<[Data]>([])
        let reader = BackendContractSampleReader()
        let keyPair = try reader.readSealedCredential().makeKeyPair()
        let client = BackendClient(
            fetchResponse: { route throws(APIError) in
                bodies.withValue { $0.append(route.body ?? Data()) }
                throw .http(statusCode: 503)
            }
        )
        let provider = SharedBackendAIProvider(
            makeClient: { client },
            makeKeyPair: { keyPair }
        )
        let sample = try reader.read("ai-credentials-request.json")

        // When
        _ = try await provider.issueCredential(providerId: "anthropic")

        // Then
        #expect(bodies.value.count == 1)
        let body = try #require(bodies.value.first)
        #expect(
            try JSONDecoder().decode([String: String].self, from: body)
                == JSONDecoder().decode([String: String].self, from: sample)
        )
    }

    /// 驗證每次請求都使用新的金鑰對，而且都解得開後端以它加密的憑證
    ///
    /// - Throws: 取得憑證失敗時丟出錯誤
    @Test("每次請求都使用新的金鑰對，都解得開憑證")
    func issueCredential_連續兩次_公鑰不同且都解得開() async throws {
        // Given
        let publicKeys = LockedValue<[Data]>([])
        let client = BackendClient(issuing: "fake-credential", recording: publicKeys)
        let provider = SharedBackendAIProvider(makeClient: { client })

        // When
        let first = try await provider.issueCredential(providerId: "anthropic")
        let second = try await provider.issueCredential(providerId: "anthropic")

        // Then
        #expect(describe(first) == "issued:api_key:fake-credential:3540")
        #expect(describe(second) == "issued:api_key:fake-credential:3540")
        #expect(publicKeys.value.map(\.count) == [32, 32])
        #expect(Set(publicKeys.value).count == 2)
    }

    // spectra-scenario: backend-client-access / The backend adds fields and a provider
    // spectra-scenario: backend-client-access / The published contract changes
    /// 驗證憑證樣本和多了欄位的未來版讀出相同的憑證，不認得的種類照樣交出原文
    ///
    /// - Parameters:
    ///   - name: 樣本的檔名
    ///   - expected: 樣本寫明的種類、內容與秒數
    /// - Throws: 讀取樣本或取得憑證失敗時丟出錯誤
    @Test(
        "憑證樣本和未來版讀出相同的憑證",
        arguments: [
            ("ai-credentials.json", "issued:access_token:example-provider-key-not-real:3540"),
            ("ai-credentials-api-key.json", "issued:api_key:example-provider-key-not-real:86400"),
            (
                "ai-credentials-unknown-type.json",
                "issued:example_future_type:example-provider-key-not-real:3540"
            ),
        ]
    )
    func issueCredential_憑證樣本與未來版_結果相同(name: String, expected: String) async throws {
        // Given
        let keyPair = try BackendContractSampleReader().readSealedCredential().makeKeyPair()
        var results: [String] = []

        // When
        for file in [name, "future/\(name)"] {
            let client = try makeClient(respondingWith: file)
            let provider = SharedBackendAIProvider(
                makeClient: { client },
                makeKeyPair: { keyPair }
            )
            results.append(describe(try await provider.issueCredential(providerId: "anthropic")))
        }

        // Then
        #expect(results == [expected, expected])
    }

    // spectra-scenario: backend-client-access / The backend adds fields and a provider
    // spectra-scenario: backend-client-access / The published contract changes
    /// 驗證選單樣本和多了欄位與供應商的未來版，讀到的 `anthropic` 相同，新的供應商也原樣交出
    ///
    /// - Throws: 讀取樣本或取得選單失敗時丟出錯誤
    @Test("選單樣本和未來版的 anthropic 相同")
    func fetchModelMenu_選單樣本與未來版_讀到相同的供應商() async throws {
        // Given
        let expected = "anthropic:example-model-small:example-model-small=Example Model Small,"
            + "example-model-large=Example Model Large"
        var supported: [[String]] = []
        var providerCounts: [Int] = []

        // When
        for file in ["ai-models.json", "future/ai-models.json"] {
            let client = try makeClient(respondingWith: file)
            let provider = SharedBackendAIProvider(makeClient: { client })
            let result = try await provider.fetchModelMenu()
            guard case .success(let success) = result.sealedType() else {
                Issue.record("讀不懂 \(file)")
                return
            }
            supported.append(
                success.value.providers.filter { $0.id == "anthropic" }.map(describe)
            )
            providerCounts.append(success.value.providers.count)
        }

        // Then
        #expect(supported == [[expected], [expected]])
        #expect(providerCounts == [1, 2])
    }

    /// 驗證每一種 `APIError` 都交回自己的類別
    ///
    /// - Parameter testCase: 底層錯誤與預期的類別
    /// - Throws: 能力呼叫失敗時丟出錯誤
    @Test("每一種 APIError 交回對應的失敗類別", arguments: NetworkFailureTestSupport().makeCases())
    func issueCredentialAndFetchModelMenu_請求失敗_交回對應的類別(
        testCase: NetworkFailureTestSupport.Case
    ) async throws {
        // Given
        let client = BackendClient(fetchResponse: { _ throws(APIError) in throw testCase.error })
        let provider = SharedBackendAIProvider(makeClient: { client })

        // When
        let credential = try await provider.issueCredential(providerId: "anthropic")
        let menu = try await provider.fetchModelMenu()

        // Then
        #expect(describe(credential) == "failed:\(testCase.label)")
        guard case .failed(let failed) = menu.sealedType() else {
            Issue.record("請求失敗卻回傳選單")
            return
        }
        #expect(failureSupport.label(of: failed.value.failure) == testCase.label)
    }

    /// 驗證呼叫端取消時丟出取消錯誤，底層因取消丟出的傳輸錯誤不當成失敗結果
    ///
    /// - Parameter operation: 執行的操作
    @Test("取消後丟出取消錯誤，不交回失敗結果", arguments: Operation.allCases)
    func issueCredentialAndFetchModelMenu_呼叫端取消_丟出取消錯誤(operation: Operation) async {
        // Given
        let started = Signal()
        let client = BackendClient(
            fetchResponse: { _ throws(APIError) in
                started.send()
                try? await Signal().sleepUntilCancelled()  // 只等取消，結束原因不需要
                throw .transport(underlying: TestErrors().makeUnderlyingError(message: "cancelled"))
            }
        )
        let provider = KotlinReference(SharedBackendAIProvider(makeClient: { client }))
        let task = Task {
            switch operation {
            case .issueCredential:
                _ = try await provider.object.issueCredential(providerId: "anthropic")

            case .fetchModelMenu:
                _ = try await provider.object.fetchModelMenu()
            }
        }
        await started.wait()

        // When
        task.cancel()

        // Then
        await #expect(throws: CancellationError.self) { try await task.value }
    }

    /// 驗證建立能力時不取用後端的用戶端，也不產生金鑰對
    @Test("建立時不取用用戶端，也不產生金鑰對")
    func init_建立能力_不取用用戶端() {
        // Given
        let accesses = EventLog()

        // When
        _ = SharedBackendAIProvider(
            makeClient: {
                accesses.append("client")
                return .unset
            },
            makeKeyPair: {
                accesses.append("keyPair")
                return AICredentialKeyPair()
            }
        )

        // Then
        #expect(accesses.events.isEmpty)
    }
}

// MARK: - Nested Types

extension SharedBackendAIProviderTests {

    /// 可以被取消的操作
    enum Operation: CaseIterable, Sendable {

        /// 取得憑證
        case issueCredential

        /// 取得模型選單
        case fetchModelMenu
    }
}

// MARK: - Private Method

private extension SharedBackendAIProviderTests {

    /// 建立以契約樣本回答的用戶端
    ///
    /// - Parameter file: 樣本的檔名
    /// - Returns: 每個請求都回 HTTP 200 與樣本內容的用戶端
    /// - Throws: 讀不到樣本時丟出錯誤
    func makeClient(respondingWith file: String) throws -> BackendClient {
        let response = BackendResponse(
            statusCode: 200,
            body: try BackendContractSampleReader().read(file)
        )
        return BackendClient(fetchResponse: { _ throws(APIError) in response })
    }

    /// 把取得憑證的結果寫成可以比對的文字；憑證都是測試用的假值
    ///
    /// - Parameter result: 平台能力交回的結果
    /// - Returns: 結果的種類與內容
    func describe(_ result: any SharedCapabilities.AICredentialIssueResult) -> String {
        switch result.sealedType() {
        case .issued(let issued):
            let credential = issued.value.credential
            return "issued:\(credential.type):\(credential.secret.reveal()):\(credential.expiresAfterSeconds)"

        case .notOffered:
            return "notOffered"

        case .failed(let failed):
            return "failed:\(failureSupport.label(of: failed.value.failure))"
        }
    }

    /// 把選單的供應商寫成可以比對的文字
    ///
    /// - Parameter provider: 選單的供應商
    /// - Returns: 供應商代碼、預設模型與模型清單
    func describe(_ provider: SharedCapabilities.AIMenuProvider) -> String {
        let models = provider.models.map { "\($0.id)=\($0.name)" }.joined(separator: ",")
        return "\(provider.id):\(provider.defaultModel):\(models)"
    }
}
