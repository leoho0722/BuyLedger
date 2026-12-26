//
//  LookupManagementStoreFactory.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedData
import BuyLedgerSharedPresentation
import ComposableArchitecture

/// 建立商品類別或對帳狀態管理頁的共用 Store 與承接它的 handle
struct LookupManagementStoreFactory: Sendable {

    // MARK: - Properties

    /// 依主檔種類建立一個新的 handle，Store 建立時就開始讀取主檔；在主執行緒呼叫
    ///
    /// - Parameter kind: 管理頁的主檔種類
    /// - Returns: 新的 handle，由移除元素的父層關閉
    var make: Make
}

// MARK: - Init

extension LookupManagementStoreFactory {

    /// 以共用物件建立正式的工廠
    ///
    /// - Parameter environment: App 的共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(make: { kind in
            // 由 reducer 呼叫，reducer 在主執行緒執行但沒有標記 actor
            MainActor.assumeIsolated {
                SharedStoreHandle(
                    source: Self.source(
                        of: environment.object.makeLookupManagementStore(
                            kind: Self.sharedKind(of: kind)
                        )
                    )
                )
            }
        })
    }
}

// MARK: - Nested Types

extension LookupManagementStoreFactory {

    /// 主檔管理頁的 handle 型別，這一頁沒有交給父層的輸出
    typealias Handle = SharedStoreHandle<
        LookupManagementViewState,
        any SharedPresentation.lookups.management.LookupManagementIntent,
        Never
    >

    /// 主檔管理頁的宿主型別
    typealias Host = SharedStoreHost<
        LookupManagementViewState,
        any SharedPresentation.lookups.management.LookupManagementIntent,
        Never
    >

    /// 主檔管理頁宿主的 Store 入口型別
    typealias Source = SharedStoreSource<
        LookupManagementViewState,
        any SharedPresentation.lookups.management.LookupManagementIntent,
        Never
    >

    /// `make` 的函式型別
    ///
    /// - Parameter kind: 管理頁的主檔種類
    typealias Make = @Sendable (_ kind: LookupManagedKind) -> Handle
}

// MARK: - DependencyKey

extension LookupManagementStoreFactory: DependencyKey {

    // 沒有宣告 `testValue`：測試沒有覆寫就取用時，預設實作回報問題

    /// 正式 App 以共用資料庫建立 Store
    ///
    /// - Note: 必須是 computed property，測試才能用 `withDependencies` 換掉共用物件
    static var liveValue: Self {
        @Dependency(\.sharedEnvironment) var environment
        guard let environment else {
            fatalError(
                "sharedEnvironment must be injected before LookupManagementStoreFactory.liveValue."
            )
        }
        return Self(environment: environment)
    }

    #if DEBUG

    /// Preview 顯示固定的主檔清單，不建立 Store 也不需要資料庫
    static var previewValue: Self {
        assert(
            RuntimeEnvironment.allowsPreviewStub,
            "LookupManagementStoreFactory.previewValue 只能在 Preview、UI Test 或單元測試中使用"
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

    /// 供父功能放入主檔管理頁元素時建立 Store
    var lookupManagementStoreFactory: LookupManagementStoreFactory {
        get { self[LookupManagementStoreFactory.self] }
        set { self[LookupManagementStoreFactory.self] = newValue }
    }
}

// MARK: - Private Method

private extension LookupManagementStoreFactory {

    /// 把外觀類別的成員接成宿主的入口
    ///
    /// - Parameter facade: 主檔管理頁的共用 Store
    /// - Returns: 宿主的入口
    @MainActor
    static func source(
        of facade: SharedPresentation.lookups.management.LookupManagementStoreFacade
    ) -> Source {
        Source(
            state: facade.state,
            outputSequence: facade.outputSequence,
            currentState: {
                facade.currentState()
            },
            makeViewState: { LookupManagementViewState($0) },
            send: { facade.send(intent: $0) },
            // 共用模組的主檔管理頁沒有輸出
            takeOutputs: { [] },
            close: { facade.close() }
        )
    }

    /// 建立 Store 時使用的共用模組主檔種類
    ///
    /// - Parameter kind: 管理頁的主檔種類
    /// - Returns: 共用模組的主檔種類
    static func sharedKind(of kind: LookupManagedKind) -> SharedData.LedgerManagedLookupKind {
        switch kind {
        case .category:
            return .CATEGORY

        case .reconciliationStatus:
            return .RECONCILIATION_STATUS
        }
    }
}
