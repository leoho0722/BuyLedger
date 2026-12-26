//
//  CampaignEditFormStoreFactory.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import ComposableArchitecture

/// 建立開團表單的共用 Store 與承接它的 handle
struct CampaignEditFormStoreFactory: Sendable {

    // MARK: - Properties

    /// 建立一個新的 handle，編輯時 Store 建立後就開始讀取開團；在主執行緒呼叫
    ///
    /// - Parameter campaignID: 要編輯的開團識別值；新增時為 `nil`
    /// - Returns: 新的 handle，由移除元素的父層關閉
    var make: Make
}

// MARK: - Init

extension CampaignEditFormStoreFactory {

    /// 以共用物件建立正式的工廠
    ///
    /// - Parameter environment: App 的共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(make: { campaignID in
            // 由 reducer 呼叫，reducer 在主執行緒執行但沒有標記 actor
            MainActor.assumeIsolated {
                SharedStoreHandle(
                    source: Self.source(
                        of: environment.object.makeCampaignEditFormStore(campaignId: campaignID)
                    )
                )
            }
        })
    }
}

// MARK: - Nested Types

extension CampaignEditFormStoreFactory {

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
    typealias Make = @Sendable (_ campaignID: Campaign.ID?) -> Handle
}

// MARK: - DependencyKey

extension CampaignEditFormStoreFactory: DependencyKey {

    // 沒有宣告 `testValue`：測試沒有覆寫就取用時，預設實作回報問題

    /// 正式 App 以共用資料庫建立 Store
    ///
    /// - Note: 必須是 computed property，測試才能用 `withDependencies` 換掉共用物件
    static var liveValue: Self {
        @Dependency(\.sharedEnvironment) var environment
        guard let environment else {
            fatalError(
                "sharedEnvironment must be injected before CampaignEditFormStoreFactory.liveValue."
            )
        }
        return Self(environment: environment)
    }

    #if DEBUG

    /// Preview 顯示固定的開團表單，不建立 Store 也不需要資料庫
    static var previewValue: Self {
        assert(
            RuntimeEnvironment.allowsPreviewStub,
            "CampaignEditFormStoreFactory.previewValue 只能在 Preview、UI Test 或單元測試中使用"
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

    /// 供開團分頁呈現新增與編輯表單時建立 Store
    var campaignEditFormStoreFactory: CampaignEditFormStoreFactory {
        get { self[CampaignEditFormStoreFactory.self] }
        set { self[CampaignEditFormStoreFactory.self] = newValue }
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
