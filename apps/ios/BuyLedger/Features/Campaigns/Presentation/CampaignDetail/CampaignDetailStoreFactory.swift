//
//  CampaignDetailStoreFactory.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import ComposableArchitecture

/// 建立開團詳情的共用 Store 與承接它的 handle
struct CampaignDetailStoreFactory: Sendable {

    // MARK: - Properties

    /// 建立一個新的 handle，Store 建立時就開始讀取開團與訂單；在主執行緒呼叫
    ///
    /// - Parameter request: 要顯示的開團與初始的篩選
    /// - Returns: 新的 handle，由移除元素的父層關閉
    var make: Make
}

// MARK: - Init

extension CampaignDetailStoreFactory {

    /// 以共用物件建立正式的工廠
    ///
    /// - Parameter environment: App 的共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(make: { request in
            // 由 reducer 呼叫，reducer 在主執行緒執行但沒有標記 actor
            MainActor.assumeIsolated {
                SharedStoreHandle(
                    source: Self.source(
                        of: environment.object.makeCampaignDetailStore(
                            campaignId: request.campaignID,
                            isShowingUnpaidOnly: request.isShowingUnpaidOnly
                        ),
                        campaignID: request.campaignID
                    )
                )
            }
        })
    }
}

// MARK: - Nested Types

extension CampaignDetailStoreFactory {

    /// 建立 Store 時決定的內容
    struct Request: Equatable, Sendable {

        /// 要顯示詳情的開團識別值
        let campaignID: Campaign.ID

        /// 開啟時是否只顯示尚未全部收款的客戶
        let isShowingUnpaidOnly: Bool
    }

    /// 開團詳情的 handle 型別
    typealias Handle = SharedStoreHandle<
        CampaignDetailViewState,
        any SharedPresentation.campaigns.CampaignDetailIntent,
        CampaignDetailViewOutput
    >

    /// 開團詳情的宿主型別
    typealias Host = SharedStoreHost<
        CampaignDetailViewState,
        any SharedPresentation.campaigns.CampaignDetailIntent,
        CampaignDetailViewOutput
    >

    /// 開團詳情宿主的 Store 入口型別
    typealias Source = SharedStoreSource<
        CampaignDetailViewState,
        any SharedPresentation.campaigns.CampaignDetailIntent,
        CampaignDetailViewOutput
    >

    /// `make` 的函式型別
    typealias Make = @Sendable (_ request: Request) -> Handle
}

// MARK: - DependencyKey

extension CampaignDetailStoreFactory: DependencyKey {

    // 沒有宣告 `testValue`：測試沒有覆寫就取用時，預設實作回報問題

    /// 正式 App 以共用資料庫建立 Store
    ///
    /// - Note: 必須是 computed property，測試才能用 `withDependencies` 換掉共用物件
    static var liveValue: Self {
        @Dependency(\.sharedEnvironment) var environment
        guard let environment else {
            fatalError(
                "sharedEnvironment must be injected before CampaignDetailStoreFactory.liveValue."
            )
        }
        return Self(environment: environment)
    }

    #if DEBUG

    /// Preview 顯示固定的開團詳情，不建立 Store 也不需要資料庫
    static var previewValue: Self {
        assert(
            RuntimeEnvironment.allowsPreviewStub,
            "CampaignDetailStoreFactory.previewValue 只能在 Preview、UI Test 或單元測試中使用"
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

    /// 供開團分頁推入詳情時建立 Store
    var campaignDetailStoreFactory: CampaignDetailStoreFactory {
        get { self[CampaignDetailStoreFactory.self] }
        set { self[CampaignDetailStoreFactory.self] = newValue }
    }
}

// MARK: - Private Method

private extension CampaignDetailStoreFactory {

    /// 把外觀類別的成員接成宿主的入口
    ///
    /// - Parameters:
    ///   - facade: 開團詳情的共用 Store
    ///   - campaignID: 詳情顯示的開團識別值
    /// - Returns: 宿主的入口
    @MainActor
    static func source(
        of facade: SharedPresentation.campaigns.CampaignDetailStoreFacade,
        campaignID: Campaign.ID
    ) -> Source {
        let reader = SharedFieldReader(screenName: "開團詳情")
        return Source(
            state: facade.state,
            outputSequence: facade.outputSequence,
            currentState: {
                facade.currentState()
            },
            makeViewState: {
                CampaignDetailViewState($0, campaignID: campaignID, reader: reader)
            },
            send: { facade.send(intent: $0) },
            takeOutputs: {
                facade.takeOutputs().map { CampaignDetailViewOutput($0) }
            },
            close: { facade.close() }
        )
    }
}
