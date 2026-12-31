//
//  LookupManagementStoreFactory.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation

/// 建立商品類別或對帳狀態管理頁的共用 Store 與承接它的 handle
struct LookupManagementStoreFactory: Sendable {

    // MARK: - Properties

    /// 依主檔種類建立一個新的 handle，Store 建立時就開始讀取主檔
    ///
    /// - Parameter kind: 管理頁的主檔種類
    /// - Returns: 新的 handle，由移除元素的父層關閉
    var make: Make
}

// MARK: - Init

/// 寫在 extension 才能保留合成的 memberwise init
extension LookupManagementStoreFactory {

    /// 以共用物件建立正式的工廠，每次建立都使用同一個共用資料庫
    ///
    /// - Parameter environment: App 的共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(
            make: { kind in
                SharedStoreHandle(
                    source: Source(
                        environment.object.makeLookupManagementStore(
                            kind: kind.sharedKind
                        )
                    )
                )
            }
        )
    }
}

private extension LookupManagementStoreFactory.Source {

    /// 把外觀類別的成員接成宿主的入口
    ///
    /// - Parameter facade: 主檔管理頁的共用 Store
    init(_ facade: SharedPresentation.lookups.management.LookupManagementStoreFacade) {
        self.init(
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
    typealias Make = @MainActor @Sendable (_ kind: LookupManagedKind) -> Handle
}

// MARK: - Computed Properties

#if DEBUG

extension LookupManagementStoreFactory {

    /// Preview 顯示固定的主檔清單，不建立 Store 也不需要資料庫
    static var previewValue: Self {
        assert(
            RuntimeEnvironment().allowsPreviewStub,
            "LookupManagementStoreFactory.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(make: { _ in Handle(fixed: .sample) })
    }
}

#endif

private extension LookupManagedKind {

    /// 建立 Store 時使用的共用模組主檔種類
    var sharedKind: SharedPresentation.lookups.management.LookupManagementKind {
        switch self {
        case .category:
            .CATEGORY

        case .reconciliationStatus:
            .RECONCILIATION_STATUS
        }
    }
}
