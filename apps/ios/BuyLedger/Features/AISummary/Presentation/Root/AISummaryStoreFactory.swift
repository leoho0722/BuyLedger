//
//  AISummaryStoreFactory.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import ComposableArchitecture

/// 建立 AI 摘要的共用 Store 與承接它的 handle
struct AISummaryStoreFactory: Sendable {

    // MARK: - Properties

    /// 建立一個新的 handle，Store 建立時就開始產生摘要；在主執行緒呼叫
    ///
    /// - Parameter request: 要產生的摘要
    /// - Returns: 新的 handle，由移除元素的父層關閉
    var make: Make
}

// MARK: - Init

extension AISummaryStoreFactory {

    /// 以共用物件建立正式的工廠
    ///
    /// - Parameter environment: App 的共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(make: { request in
            // 由 reducer 呼叫，reducer 在主執行緒執行但沒有標記 actor
            MainActor.assumeIsolated {
                SharedStoreHandle(
                    source: Self.source(
                        of: environment.object.makeAiSummaryStore(
                            prompt: request.prompt,
                            providerId: request.provider.rawValue,
                            model: request.model
                        )
                    )
                )
            }
        })
    }
}

// MARK: - Nested Types

extension AISummaryStoreFactory {

    /// 建立 Store 時決定的摘要內容，之後重試也使用同一份
    struct Request: Equatable, Sendable {

        /// 已組好、要送給 AI 的完整指令
        let prompt: String

        /// 產生摘要的 AI 供應商
        let provider: AISummaryProvider

        /// 使用的模型名稱，屬於 `provider`
        let model: String
    }

    /// AI 摘要的 handle 型別
    typealias Handle = SharedStoreHandle<
        AISummaryViewState,
        any SharedPresentation.aisummary.AiSummaryIntent,
        AISummaryViewOutput
    >

    /// AI 摘要宿主的 Store 入口型別
    typealias Source = SharedStoreSource<
        AISummaryViewState,
        any SharedPresentation.aisummary.AiSummaryIntent,
        AISummaryViewOutput
    >

    /// `make` 的函式型別
    typealias Make = @Sendable (_ request: Request) -> Handle
}

// MARK: - DependencyKey

extension AISummaryStoreFactory: DependencyKey {

    // 沒有宣告 `testValue`：測試沒有覆寫就取用時，預設實作回報問題

    /// 正式 App 以共用物件的平台能力建立 Store
    ///
    /// - Note: 必須是 computed property，測試才能用 `withDependencies` 換掉共用物件
    static var liveValue: Self {
        @Dependency(\.sharedEnvironment) var environment
        guard let environment else {
            fatalError(
                "sharedEnvironment must be injected before AISummaryStoreFactory.liveValue."
            )
        }
        return Self(environment: environment)
    }

    #if DEBUG

    /// Preview 顯示固定的摘要，不建立 Store 也不呼叫 AI 服務
    static var previewValue: Self {
        assert(
            RuntimeEnvironment.allowsPreviewStub,
            "AISummaryStoreFactory.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(make: { _ in
            MainActor.assumeIsolated {
                Handle(fixed: .sample)
            }
        })
    }

    #endif
}

// MARK: - DependencyValues

extension DependencyValues {

    /// 供訂單功能呈現 AI 摘要時建立 Store
    var aiSummaryStoreFactory: AISummaryStoreFactory {
        get { self[AISummaryStoreFactory.self] }
        set { self[AISummaryStoreFactory.self] = newValue }
    }
}

// MARK: - Private Method

private extension AISummaryStoreFactory {

    /// 把外觀類別的成員接成宿主的入口
    ///
    /// - Parameter facade: AI 摘要的共用 Store
    /// - Returns: 宿主的入口
    @MainActor
    static func source(
        of facade: SharedPresentation.aisummary.AiSummaryStoreFacade
    ) -> Source {
        Source(
            state: facade.state,
            outputSequence: facade.outputSequence,
            currentState: {
                facade.currentState()
            },
            makeViewState: { AISummaryViewState($0) },
            send: { facade.send(intent: $0) },
            takeOutputs: {
                facade.takeOutputs().map { AISummaryViewOutput($0) }
            },
            close: { facade.close() }
        )
    }
}
