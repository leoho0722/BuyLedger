//
//  FeeItemManagementStoreFactory.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation

/// 建立費用項目管理頁的共用 Store 與承接它的 handle
struct FeeItemManagementStoreFactory: Sendable {

    // MARK: - Properties

    /// 建立一個新的 handle，Store 建立時就開始讀取主檔
    ///
    /// - Returns: 新的 handle，由移除元素的父層關閉
    var make: Make
}

// MARK: - Init

/// 寫在 extension 才能保留合成的 memberwise init
extension FeeItemManagementStoreFactory {

    /// 以共用物件建立正式的工廠，每次建立都使用同一個共用資料庫
    ///
    /// - Parameter environment: App 的共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(
            make: {
                SharedStoreHandle(
                    source: Source(environment.object.makeFeeItemManagementStore())
                )
            }
        )
    }
}

private extension FeeItemManagementStoreFactory.Source {

    /// 把外觀類別的成員接成宿主的入口
    ///
    /// - Parameter facade: 費用項目管理頁的共用 Store
    init(_ facade: SharedPresentation.lookups.feeitems.FeeItemManagementStoreFacade) {
        let reader = SharedFieldReader(screenName: "費用項目管理頁")
        self.init(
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
    typealias Make = @MainActor @Sendable () -> Handle
}

// MARK: - Computed Properties

#if DEBUG

extension FeeItemManagementStoreFactory {

    /// Preview 顯示固定的費用項目清單，不建立 Store 也不需要資料庫
    static var previewValue: Self {
        assert(
            RuntimeEnvironment().allowsPreviewStub,
            "FeeItemManagementStoreFactory.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(make: { Handle(fixed: .sample) })
    }
}

#endif
