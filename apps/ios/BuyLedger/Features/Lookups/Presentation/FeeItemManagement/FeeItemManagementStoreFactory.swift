//
//  FeeItemManagementStoreFactory.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import ComposableArchitecture

/// 建立費用項目管理頁的共用 Store 與承接它的 handle
struct FeeItemManagementStoreFactory: Sendable {

    // MARK: - Properties

    /// 建立一個新的 handle，Store 建立時就開始讀取主檔；在主執行緒呼叫
    ///
    /// - Returns: 新的 handle，由移除元素的父層關閉
    var make: Make
}

// MARK: - Init

extension FeeItemManagementStoreFactory {

    /// 以共用物件建立正式的工廠
    ///
    /// - Parameter environment: App 的共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(make: {
            // 由 reducer 呼叫，reducer 在主執行緒執行但沒有標記 actor
            MainActor.assumeIsolated {
                SharedStoreHandle(
                    source: Self.source(of: environment.object.makeFeeItemManagementStore())
                )
            }
        })
    }
}

// MARK: - Nested Types

extension FeeItemManagementStoreFactory {

    /// 費用項目管理頁的 handle 型別，這一頁沒有交給父層的輸出
    typealias Handle = SharedStoreHandle<
        FeeItemManagementViewState,
        any SharedPresentation.lookups.feeitems.FeeItemManagementIntent,
        Never
    >

    /// 費用項目管理頁的宿主型別
    typealias Host = SharedStoreHost<
        FeeItemManagementViewState,
        any SharedPresentation.lookups.feeitems.FeeItemManagementIntent,
        Never
    >

    /// 費用項目管理頁宿主的 Store 入口型別
    typealias Source = SharedStoreSource<
        FeeItemManagementViewState,
        any SharedPresentation.lookups.feeitems.FeeItemManagementIntent,
        Never
    >

    /// `make` 的函式型別
    typealias Make = @Sendable () -> Handle
}

// MARK: - DependencyKey

extension FeeItemManagementStoreFactory: DependencyKey {

    // 沒有宣告 `testValue`：測試沒有覆寫就取用時，預設實作回報問題

    /// 正式 App 以共用資料庫建立 Store
    ///
    /// - Note: 必須是 computed property，測試才能用 `withDependencies` 換掉共用物件
    static var liveValue: Self {
        @Dependency(\.sharedEnvironment) var environment
        guard let environment else {
            fatalError(
                "sharedEnvironment must be injected before FeeItemManagementStoreFactory.liveValue."
            )
        }
        return Self(environment: environment)
    }

    #if DEBUG

    /// Preview 顯示固定的費用項目清單，不建立 Store 也不需要資料庫
    static var previewValue: Self {
        assert(
            RuntimeEnvironment.allowsPreviewStub,
            "FeeItemManagementStoreFactory.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(make: {
            MainActor.assumeIsolated {
                Handle(fixed: .sample)
            }
        })
    }

    #endif
}

// MARK: - DependencyValues

extension DependencyValues {

    /// 供父功能放入費用項目管理頁元素時建立 Store
    var feeItemManagementStoreFactory: FeeItemManagementStoreFactory {
        get { self[FeeItemManagementStoreFactory.self] }
        set { self[FeeItemManagementStoreFactory.self] = newValue }
    }
}

// MARK: - Private Method

private extension FeeItemManagementStoreFactory {

    /// 把外觀類別的成員接成宿主的入口
    ///
    /// - Parameter facade: 費用項目管理頁的共用 Store
    /// - Returns: 宿主的入口
    @MainActor
    static func source(
        of facade: SharedPresentation.lookups.feeitems.FeeItemManagementStoreFacade
    ) -> Source {
        let reader = SharedFieldReader(screenName: "費用項目管理頁")
        return Source(
            state: facade.state,
            outputSequence: facade.outputSequence,
            currentState: {
                facade.currentState()
            },
            makeViewState: { FeeItemManagementViewState($0, reader: reader) },
            send: { facade.send(intent: $0) },
            // 共用模組的費用項目管理頁沒有輸出
            takeOutputs: { [] },
            close: { facade.close() }
        )
    }
}
