//
//  CampaignListStoreFactory.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation

/// 建立開團清單的共用 Store 與承接它的 handle
struct CampaignListStoreFactory: Sendable {

    // MARK: - Properties

    /// 建立一個新的 handle，Store 建立時就開始讀取開團並判斷自動停止收單
    ///
    /// - Parameter windowID: 清單所在視窗的識別值，同一個視窗的詳情與表單使用相同的值
    /// - Returns: 新的 handle，由移除元素的父層關閉
    var make: Make
}

// MARK: - Nested Types

extension CampaignListStoreFactory {

    /// 開團清單的 handle 型別
    typealias Handle = SharedStoreHandle<
        CampaignListViewState,
        any SharedPresentation.campaigns.CampaignListIntent,
        CampaignListViewOutput
    >

    /// 開團清單的宿主型別
    typealias Host = SharedStoreHost<
        CampaignListViewState,
        any SharedPresentation.campaigns.CampaignListIntent,
        CampaignListViewOutput
    >

    /// 開團清單宿主的 Store 入口型別
    typealias Source = SharedStoreSource<
        CampaignListViewState,
        any SharedPresentation.campaigns.CampaignListIntent,
        CampaignListViewOutput
    >

    /// `make` 的函式型別
    typealias Make = @MainActor @Sendable (_ windowID: String) -> Handle
}

// MARK: - Computed Properties

#if DEBUG

extension CampaignListStoreFactory {

    /// Preview 顯示固定的開團清單，不建立 Store 也不需要資料庫
    static var previewValue: Self {
        assert(
            RuntimeEnvironment.allowsPreviewStub,
            "CampaignListStoreFactory.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(make: { _ in Handle(fixed: .sample) })
    }
}

#endif

// MARK: - Internal Method

extension CampaignListStoreFactory {

    /// 以共用物件建立正式的工廠
    ///
    /// - Parameter environment: App 的共用物件
    /// - Returns: 每次建立都使用同一個共用資料庫的工廠
    static func live(environment: KotlinReference<SharedEnvironment>) -> Self {
        Self(make: { windowID in
            SharedStoreHandle(
                source: Self.source(
                    of: environment.object.makeCampaignListStore(windowId: windowID)
                )
            )
        })
    }
}

// MARK: - Private Method

private extension CampaignListStoreFactory {

    /// 把外觀類別的成員接成宿主的入口
    ///
    /// - Parameter facade: 開團清單的共用 Store
    /// - Returns: 宿主的入口
    @MainActor
    static func source(
        of facade: SharedPresentation.campaigns.CampaignListStoreFacade
    ) -> Source {
        let reader = SharedFieldReader(screenName: "開團清單")
        return Source(
            state: facade.state,
            outputSequence: facade.outputSequence,
            currentState: {
                facade.currentState()
            },
            makeViewState: { CampaignListViewState($0, reader: reader) },
            send: { facade.send(intent: $0) },
            takeOutputs: {
                facade.takeOutputs().map { CampaignListViewOutput($0) }
            },
            close: { facade.close() }
        )
    }
}
