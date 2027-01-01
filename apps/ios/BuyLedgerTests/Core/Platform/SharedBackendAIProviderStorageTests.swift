//
//  SharedBackendAIProviderStorageTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import BuyLedgerShared
import Foundation
import Testing

@testable import BuyLedger

/// 確認後端發放的憑證沒有留在裝置上
@MainActor
@Suite(.timeLimit(.hangLimit))
struct SharedBackendAIProviderStorageTests {

    // spectra-scenario: api-key-handling / Searching the device for the credential
    /// 驗證 AI 摘要取得憑證並產生摘要之後，Keychain、UserDefaults 與 App 容器都找不到憑證
    ///
    /// - Throws: 建立或關閉共用物件、搜尋失敗時丟出錯誤
    /// - Note: 憑證由共用程式碼取得並保留在記憶體，摘要以正式 App 的連線設定送出；
    ///   模型選單同時寫進真正的 UserDefaults，確認搜尋的地方有寫入內容；搜尋時共用物件還沒關閉
    @Test("產生摘要之後，裝置上找不到憑證")
    func make_產生摘要之後_裝置上找不到憑證() async throws {
        // Given
        let credential = "fake-issued-credential-for-storage-search"
        let suiteName = "BuyLedgerTests.SharedBackendAIProviderStorageTests"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer {
            defaults.removePersistentDomain(forName: suiteName)
        }
        defaults.removePersistentDomain(forName: suiteName)
        let client = BackendClient(
            issuing: credential,
            type: "access_token",
            modelMenu: try BackendContractSampleReader().read("ai-models.json")
        )
        let ownKeys = MockCredentialStore()
        let aiSummarySupport = AISummaryServiceTestSupport()
        let directory = try TemporaryLedgerDirectory()
        let environment = KotlinReference(
            makeSharedEnvironment(
                configuration: directory.configuration(),
                bindings: SharedLedgerTestSupport().makeBindings(
                    backendAI: SharedBackendAIProvider(makeClient: { client }),
                    aiSummary: IosAISummaryBindings(
                        generator: SharedAISummaryGenerator {
                            aiSummarySupport.makeService()
                        },
                        userCredentials: SharedSecureCredentialStorage(
                            makeStore: { ownKeys }
                        )
                    ),
                    preferences: SharedPreferenceStorage(
                        makeStore: { UserDefaultsStore(suiteName: suiteName) },
                        notificationCenter: NotificationCenter()
                    )
                )
            )
        )
        MockChatURLProtocol.setStub(
            credential: credential,
            statusCode: 200,
            body: aiSummarySupport.makeSSEBody(
                aiSummarySupport.makeAnswerEvents(texts: ["本週共 3 筆"])
            )
        )

        // When
        let handle = AISummaryStoreFactory(environment: environment).make(
            AISummaryStoreFactory.Request(
                prompt: "整理訂單",
                providerID: "anthropic",
                chosenModel: "example-model-small"
            )
        )
        await handle.host.waitUntil { $0.phase != .streaming }
        let locations = try StoredContentSearch(
            text: credential,
            suiteNames: [suiteName]
        ).locations()

        // Then
        #expect(handle.host.viewState.phase == .finished(isTruncated: false))
        #expect(handle.host.viewState.summaryText == "本週共 3 筆")
        #expect(
            MockChatURLProtocol.lastRequest(credential: credential)?.headers["authorization"]
                == "Bearer \(credential)"
        )
        #expect(defaults.string(forKey: "cache.aiModelMenu") != nil)
        #expect(locations.isEmpty)
        #expect(await ownKeys.credentials.isEmpty)
        #expect(handle.close() == [])
        try await environment.object.close()
        try directory.remove()
    }
}
