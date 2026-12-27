//
//  CampaignEditFormStoreFactory.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation

/// 建立開團表單的共用 Store 與承接它的 handle
struct CampaignEditFormStoreFactory: Sendable {

    // MARK: - Properties

    /// 建立一個新的 handle，編輯時 Store 建立後就開始讀取開團
    ///
    /// - Parameter request: 所在的視窗與要編輯的開團
    /// - Returns: 新的 handle，由移除元素的父層關閉
    var make: Make
}

// MARK: - Nested Types

extension CampaignEditFormStoreFactory {

    /// 建立 Store 時決定的內容
    struct Request: Equatable, Sendable {

        /// 表單所在視窗的識別值，和同一個視窗的清單相同
        let windowID: String

        /// 要編輯的開團識別值；新增時為 `nil`
        let campaignID: Campaign.ID?
    }

    /// 開團表單的 handle 型別
    typealias Handle = SharedStoreHandle<
        CampaignEditFormViewState,
        any SharedPresentation.campaigns.CampaignEditFormIntent,
        CampaignEditFormViewOutput
    >

    /// 開團表單的宿主型別
    typealias Host = SharedStoreHost<
        CampaignEditFormViewState,
        any SharedPresentation.campaigns.CampaignEditFormIntent,
        CampaignEditFormViewOutput
    >

    /// 開團表單宿主的 Store 入口型別
    typealias Source = SharedStoreSource<
        CampaignEditFormViewState,
        any SharedPresentation.campaigns.CampaignEditFormIntent,
        CampaignEditFormViewOutput
    >

    /// `make` 的函式型別
    typealias Make = @MainActor @Sendable (_ request: Request) -> Handle
}

// MARK: - Computed Properties

#if DEBUG

extension CampaignEditFormStoreFactory {

    /// Preview 顯示固定的開團表單，不建立 Store 也不需要資料庫
    static var previewValue: Self {
        assert(
            RuntimeEnvironment.allowsPreviewStub,
            "CampaignEditFormStoreFactory.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(make: { _ in Handle(fixed: .sample) })
    }
}

#endif

// MARK: - Internal Method

extension CampaignEditFormStoreFactory {

    /// 以共用物件建立正式的工廠
    ///
    /// - Parameter environment: App 的共用物件
    /// - Returns: 每次建立都使用同一個共用資料庫的工廠
    static func live(environment: KotlinReference<SharedEnvironment>) -> Self {
        Self(make: { request in
            SharedStoreHandle(
                source: Self.source(
                    of: environment.object.makeCampaignEditFormStore(
                        windowId: request.windowID,
                        campaignId: request.campaignID
                    )
                )
            )
        })
    }
}

// MARK: - Private Method

private extension CampaignEditFormStoreFactory {

    /// 把外觀類別的成員接成宿主的入口
    ///
    /// - Parameter facade: 開團表單的共用 Store
    /// - Returns: 宿主的入口
    @MainActor
    static func source(
        of facade: SharedPresentation.campaigns.CampaignEditFormStoreFacade
    ) -> Source {
        Source(
            state: facade.state,
            outputSequence: facade.outputSequence,
            currentState: {
                facade.currentState()
            },
            makeViewState: { CampaignEditFormViewState($0) },
            send: { facade.send(intent: $0) },
            takeOutputs: {
                facade.takeOutputs().map { CampaignEditFormViewOutput($0) }
            },
            close: { facade.close() }
        )
    }
}
