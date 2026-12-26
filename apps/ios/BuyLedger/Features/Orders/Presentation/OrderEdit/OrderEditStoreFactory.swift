//
//  OrderEditStoreFactory.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation

/// 建立訂單編輯表單的共用 Store 與承接它的 handle
struct OrderEditStoreFactory: Sendable {

    // MARK: - Properties

    /// 建立一個新的 handle，Store 建立時就開始讀取訂單與主檔
    ///
    /// - Parameter seed: 開啟表單的方式：新增、編輯、合併確認或還原草稿
    /// - Returns: 新的 handle，由移除表單的父層關閉
    var make: Make
}

// MARK: - Nested Types

extension OrderEditStoreFactory {

    /// 訂單編輯表單的 handle 型別
    typealias Handle = SharedStoreHandle<
        OrderEditViewState,
        any SharedPresentation.orderedit.OrderEditIntent,
        OrderEditViewOutput
    >

    /// 訂單編輯表單的宿主型別
    typealias Host = SharedStoreHost<
        OrderEditViewState,
        any SharedPresentation.orderedit.OrderEditIntent,
        OrderEditViewOutput
    >

    /// 訂單編輯表單宿主的 Store 入口型別
    typealias Source = SharedStoreSource<
        OrderEditViewState,
        any SharedPresentation.orderedit.OrderEditIntent,
        OrderEditViewOutput
    >

    /// `make` 的函式型別
    typealias Make = @MainActor @Sendable (
        _ seed: any SharedPresentation.orderedit.OrderEditSeed
    ) -> Handle

    /// 表單把使用者的操作交給共用 Store 的函式型別
    typealias Send = @MainActor (
        _ intent: any SharedPresentation.orderedit.OrderEditIntent
    ) -> Void
}

// MARK: - Computed Properties

#if DEBUG

extension OrderEditStoreFactory {

    /// Preview 顯示固定的表單，不建立 Store 也不需要資料庫
    static var previewValue: Self {
        assert(
            RuntimeEnvironment.allowsPreviewStub,
            "OrderEditStoreFactory.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(make: { _ in Handle(fixed: .sample) })
    }
}

#endif

// MARK: - Internal Method

extension OrderEditStoreFactory {

    /// 以共用物件建立正式的工廠
    ///
    /// - Parameter environment: App 的共用物件
    /// - Returns: 每次建立都使用同一個共用資料庫的工廠
    static func live(environment: SharedEnvironment) -> Self {
        let environment = KotlinReference(environment)
        return Self(make: { seed in
            let handle = SharedStoreHandle(
                source: Self.source(
                    of: environment.object.makeOrderEditStore(seed: seed),
                    photoOrderID: Self.photoOrderID(of: seed)
                )
            )
            // 讀取完成得夠快時，第一份狀態就可以編輯，不會再有「讀取中變成可以編輯」的改變
            handle.host.focusedField = handle.host.viewState.initialFocus
            return handle
        })
    }
}

// MARK: - Private Method

private extension OrderEditStoreFactory {

    /// 把外觀類別的成員接成宿主的入口
    ///
    /// - Parameters:
    ///   - facade: 訂單編輯表單的共用 Store
    ///   - photoOrderID: 已存檔的照片所屬的訂單編號
    /// - Returns: 宿主的入口
    @MainActor
    static func source(
        of facade: SharedPresentation.orderedit.OrderEditStoreFacade,
        photoOrderID: String?
    ) -> Source {
        let reader = SharedFieldReader(screenName: "訂單編輯表單")
        return Source(
            state: facade.state,
            outputSequence: facade.outputSequence,
            currentState: {
                facade.currentState()
            },
            makeViewState: {
                OrderEditViewState($0, reader: reader, photoOrderID: photoOrderID)
            },
            send: { facade.send(intent: $0) },
            takeOutputs: {
                facade.takeOutputs().map { OrderEditViewOutput($0) }
            },
            close: { facade.close() }
        )
    }

    /// 開啟時已存檔的照片屬於哪一筆訂單；補回時會比對整個帳本，合併確認使用主訂單即可
    ///
    /// - Parameter seed: 開啟表單的方式
    /// - Returns: 訂單編號；新訂單沒有已存檔的照片時為 `nil`
    static func photoOrderID(
        of seed: any SharedPresentation.orderedit.OrderEditSeed
    ) -> String? {
        switch seed.sealedType() {
        case .existing(let existing):
            existing.value.orderId

        case .merge(let merge):
            merge.value.primaryId

        case .new, .restored:
            nil
        }
    }
}
