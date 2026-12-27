//
//  AISummaryStoreFactory.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation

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
            // 由 Coordinator 在主執行緒呼叫，`Make` 沒有標記 actor
            MainActor.assumeIsolated {
                SharedStoreHandle(
                    source: Self.source(
                        of: environment.object.makeAiSummaryStore(
                            prompt: request.prompt,
                            providerId: request.providerID,
                            chosenModel: request.chosenModel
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

        /// 產生摘要的 AI 供應商識別碼
        let providerID: String

        /// 使用者選擇的模型；`nil` 代表跟隨預設，實際使用的模型由共用模組依後端的選單決定
        let chosenModel: String?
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

// MARK: - Computed Properties

#if DEBUG

extension AISummaryStoreFactory {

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
}

#endif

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
