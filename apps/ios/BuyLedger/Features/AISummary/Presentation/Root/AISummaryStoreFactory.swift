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

    /// 建立一個新的 handle，Store 建立時就開始產生摘要
    ///
    /// - Parameter request: 要產生的摘要
    /// - Returns: 新的 handle，由移除元素的父層關閉
    var make: Make
}

// MARK: - Init

/// 寫在 extension 才能保留合成的 memberwise init
extension AISummaryStoreFactory {

    /// 以共用物件建立正式的工廠，每次建立都使用同一個共用資料庫
    ///
    /// - Parameter environment: App 的共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(
            make: { request in
                SharedStoreHandle(
                    source: Source(
                        environment.object.makeAISummaryStore(
                            prompt: request.prompt,
                            providerId: request.providerID,
                            chosenModel: request.chosenModel
                        )
                    )
                )
            }
        )
    }
}

private extension AISummaryStoreFactory.Source {

    /// 把共用 Store 的成員接成宿主的入口
    ///
    /// - Parameter store: AI 摘要的共用 Store
    init(_ store: SharedPresentation.aisummary.AISummaryStore) {
        self.init(
            state: store.state,
            outputSequence: store.outputSequence,
            currentState: {
                store.currentState()
            },
            makeViewState: { AISummaryViewState($0) },
            send: { store.send(intent: $0) },
            takeOutputs: {
                store.takeOutputs().map { AISummaryViewOutput($0) }
            },
            close: { store.close() }
        )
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
        any SharedPresentation.aisummary.AISummaryIntent,
        AISummaryViewOutput
    >

    /// AI 摘要宿主的 Store 入口型別
    typealias Source = SharedStoreSource<
        AISummaryViewState,
        any SharedPresentation.aisummary.AISummaryIntent,
        AISummaryViewOutput
    >

    /// `make` 的函式型別
    typealias Make = @MainActor @Sendable (_ request: Request) -> Handle
}

// MARK: - Computed Properties

#if DEBUG

extension AISummaryStoreFactory {

    /// Preview 顯示固定的摘要，不建立 Store 也不呼叫 AI 服務
    static var previewValue: Self {
        assert(
            RuntimeEnvironment().allowsPreviewStub,
            "AISummaryStoreFactory.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(
            make: { _ in Handle(fixed: .sample) }
        )
    }
}

#endif
