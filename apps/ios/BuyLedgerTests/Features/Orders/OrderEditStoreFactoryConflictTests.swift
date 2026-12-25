//
//  OrderEditStoreFactoryConflictTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// 訂單在表單開啟期間被別處改過時的測試，涵蓋列出的欄位、以最新內容繼續、捨棄、訂單已刪除與合併來源已變更
///
/// - Note: 狀態或輸出沒有出現時以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct OrderEditStoreFactoryConflictTests {

    // spectra-scenario: order-write-ordering / Continuing on the current content
    /// 驗證別處改了類別時第一次儲存不寫入並列出類別，以最新內容繼續後保留自己改的備註，再儲存才寫入
    ///
    /// - Throws: 建立資料庫、讀寫訂單或關閉資料庫失敗時丟出錯誤
    @Test("以最新內容繼續時保留自己改過的欄位")
    func conflict_別處改了類別後繼續_保留備註並採用新類別() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let service = OrderEditStoreTestSupport.makeOrderService(environment)
            let original = OrderEditStoreTestSupport.makeOrder()
            let current = OrderEditStoreTestSupport.makeOrder(categories: ["食品"])
            try await service.createOrder(original)
            let handle = await openExistingForm(in: environment)
            handle.host.send(Intent.NotesChanged(notes: "新的備註"))
            handle.host.focusedField = .notes
            try await service.saveOrder(current, original)

            // When
            handle.host.send(Intent.SaveTapped.shared)
            await handle.host.waitUntil { $0.phase.isConflict }
            let conflicted = handle.host.viewState
            let focusInConflict = handle.host.focusedField
            let ordersInConflict = try await service.fetchOrders()
            let outputsInConflict = handle.host.takeOutputs()
            handle.host.send(Intent.ConflictContinueTapped.shared)
            let continued = handle.host.viewState
            handle.host.send(Intent.SaveTapped.shared)
            let outputs = await handle.host.waitForOutputs()

            // Then
            let orders = try await service.fetchOrders()
            #expect(
                conflicted.phase == .conflict(fields: [
                    OrderEditConflictField(
                        id: "CATEGORIES",
                        title: "orders.list.label.itemCategory",
                        current: .names(["食品"]),
                        entered: .names(["美妝"])
                    ),
                ])
            )
            #expect(conflicted.isDismissDisabled)
            #expect(!conflicted.canSave)
            #expect(focusInConflict == nil)
            #expect(ordersInConflict == [current])
            #expect(outputsInConflict == [])
            #expect(continued.phase == .editing)
            #expect(continued.editor?.form.categories == ["食品"])
            #expect(continued.editor?.form.notes == "新的備註")
            #expect(outputs == [.orderUpdated(orderID: "A0001")])
            #expect(
                orders == [
                    OrderEditStoreTestSupport.makeOrder(categories: ["食品"], notes: "新的備註"),
                ]
            )
            #expect(handle.close().isEmpty)
        }
    }

    // spectra-scenario: order-write-ordering / Both sides changed the same field
    /// 驗證兩邊都改了客戶實付時並列兩個金額，繼續後表單是自己輸入的值，資料庫在再次儲存之前不變
    ///
    /// - Throws: 建立資料庫、讀寫訂單或關閉資料庫失敗時丟出錯誤
    @Test("兩邊改了同一個欄位時，繼續後保留自己輸入的值")
    func conflict_兩邊改了同一個欄位_繼續後保留輸入() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let service = OrderEditStoreTestSupport.makeOrderService(environment)
            let original = OrderEditStoreTestSupport.makeOrder()
            let current = OrderEditStoreTestSupport.makeOrder(chargedAmount: 1_100)
            try await service.createOrder(original)
            let handle = await openExistingForm(in: environment)
            handle.host.send(Intent.AmountChanged(field: .CHARGED_AMOUNT, text: "1200"))
            try await service.saveOrder(current, original)

            // When
            handle.host.send(Intent.SaveTapped.shared)
            await handle.host.waitUntil { $0.phase.isConflict }
            let conflicted = handle.host.viewState
            handle.host.send(Intent.ConflictContinueTapped.shared)

            // Then
            let orders = try await service.fetchOrders()
            #expect(
                conflicted.phase == .conflict(fields: [
                    OrderEditConflictField(
                        id: "CHARGED_AMOUNT",
                        title: "orders.edit.label.customerPayment",
                        current: .amount(1_100),
                        entered: .amount(1_200)
                    ),
                ])
            )
            #expect(handle.host.viewState.editor?.form.chargedAmount == 1_200)
            #expect(handle.host.viewState.canSave)
            #expect(orders == [current])
            #expect(handle.close().isEmpty)
        }
    }

    // spectra-scenario: order-write-ordering / Discarding the changes
    /// 驗證衝突時捨棄修改會先要求刪除新挑選照片的暫存檔再關閉，訂單維持別處存的內容，暫存檔由照片服務刪除
    ///
    /// - Throws: 建立資料庫、寫入照片、讀寫訂單或關閉資料庫失敗時丟出錯誤
    @Test("捨棄修改時關閉表單並刪除新挑選的照片")
    func conflict_捨棄修改_關閉並刪除暫存照片() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let service = OrderEditStoreTestSupport.makeOrderService(environment)
            let original = OrderEditStoreTestSupport.makeOrder()
            let current = OrderEditStoreTestSupport.makeOrder(notes: "別處的備註")
            try await service.createOrder(original)
            let staged = try OrderEditStoreTestSupport.makeStagedPhoto(
                id: "P1",
                content: Data("新照片".utf8),
                in: environment
            )
            let photoService = PhotoService.live(
                writer: StagedPhotoWriter(environment: environment.object, makeUUID: { UUID() })
            )
            let handle = await openExistingForm(in: environment)
            handle.host.send(PhotoImportResult(photos: [staged], failedCount: 0).importedIntent)
            try await service.saveOrder(current, original)
            handle.host.send(Intent.SaveTapped.shared)
            await handle.host.waitUntil { $0.phase.isConflict }
            let isPhotoKeptInConflict = FileManager.default.fileExists(atPath: staged.path)

            // When
            handle.host.send(Intent.ConflictDiscardTapped.shared)
            let outputs = handle.host.takeOutputs()
            for case .stagedPhotosDiscarded(let paths) in outputs {
                await photoService.discardStagedPhotos(paths)
            }

            // Then
            let orders = try await service.fetchOrders()
            let photos = try await service.fetchOrderPhotos("A0001")
            #expect(isPhotoKeptInConflict)
            #expect(outputs == [.stagedPhotosDiscarded(paths: [staged.path]), .closed])
            #expect(!FileManager.default.fileExists(atPath: staged.path))
            #expect(orders == [current])
            #expect(photos == [])
            #expect(handle.close().isEmpty)
        }
    }

    // spectra-scenario: order-write-ordering / Two windows replace the photos of one order
    /// 驗證兩個表單各換一張照片時，後存的不寫入並把照片列為不同的欄位，先存的照片還在
    ///
    /// - Throws: 建立資料庫、寫入照片、讀寫訂單或關閉資料庫失敗時丟出錯誤
    @Test("兩個視窗各換一張照片時，後存的列出照片不同")
    func conflict_兩個表單各換照片_後存的不寫入() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let service = OrderEditStoreTestSupport.makeOrderService(environment)
            try await service.createOrder(OrderEditStoreTestSupport.makeOrder())
            let firstContent = Data("第一個視窗".utf8)
            let secondContent = Data("第二個視窗".utf8)
            let firstPhoto = try OrderEditStoreTestSupport.makeStagedPhoto(
                id: "P1",
                content: firstContent,
                in: environment
            )
            let secondPhoto = try OrderEditStoreTestSupport.makeStagedPhoto(
                id: "P2",
                content: secondContent,
                in: environment
            )
            let first = await openExistingForm(in: environment)
            let second = await openExistingForm(in: environment)
            first.host.send(PhotoImportResult(photos: [firstPhoto], failedCount: 0).importedIntent)
            second.host.send(
                PhotoImportResult(photos: [secondPhoto], failedCount: 0).importedIntent
            )
            first.host.send(Intent.SaveTapped.shared)
            let firstOutputs = await first.host.waitForOutputs()

            // When
            second.host.send(Intent.SaveTapped.shared)
            await second.host.waitUntil { $0.phase.isConflict }

            // Then
            let photos = try await service.fetchOrderPhotos("A0001")
            let storedPhoto = OrderEditPhoto(
                id: firstContent.sha256,
                reference: OrderPhotoReference(
                    savedPhotoHash: firstContent.sha256,
                    orderID: "A0001"
                )
            )
            let pickedPhoto = OrderEditPhoto(
                id: "P2",
                reference: OrderPhotoReference(stagedPhotoPath: secondPhoto.path)
            )
            #expect(firstOutputs == [.orderUpdated(orderID: "A0001")])
            #expect(
                second.host.viewState.phase == .conflict(fields: [
                    OrderEditConflictField(
                        id: "PHOTOS",
                        title: "orders.edit.label.orderPhotos",
                        current: .photos([storedPhoto]),
                        entered: .photos([pickedPhoto])
                    ),
                ])
            )
            #expect(pickedPhoto.reference.sha256 == secondContent.sha256)
            #expect(photos == [firstContent])
            #expect(first.close().isEmpty)
            #expect(second.close().isEmpty)
        }
    }

    // spectra-scenario: order-write-ordering / Saving a form after the order was deleted
    /// 驗證訂單在別處刪除之後儲存，不新增訂單並說明訂單已不存在，只能關閉
    ///
    /// - Throws: 建立資料庫、讀寫訂單或關閉資料庫失敗時丟出錯誤
    @Test("訂單已刪除時不新增訂單，只能關閉")
    func save_訂單已在別處刪除_說明並只能關閉() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let service = OrderEditStoreTestSupport.makeOrderService(environment)
            try await service.createOrder(OrderEditStoreTestSupport.makeOrder())
            let handle = await openExistingForm(in: environment)
            handle.host.send(Intent.NotesChanged(notes: "新的備註"))
            try await service.removeOrder("A0001")

            // When
            handle.host.send(Intent.SaveTapped.shared)
            await handle.host.waitUntil { $0.phase == .deleted }
            let deleted = handle.host.viewState
            handle.host.send(Intent.CancelTapped.shared)

            // Then
            let orders = try await service.fetchOrders()
            #expect(!deleted.canSave)
            #expect(!deleted.isDiscardConfirmationPresented)
            #expect(handle.host.takeOutputs() == [.closed])
            #expect(orders == [])
            #expect(handle.close().isEmpty)
        }
    }

    // spectra-scenario: order-write-ordering / A merge source changed before the merge was saved
    /// 驗證合併確認期間來源的金額改過時不新增合併訂單，說明來源已更新，來源維持目前的內容
    ///
    /// - Throws: 建立資料庫、讀寫訂單或關閉資料庫失敗時丟出錯誤
    @Test("合併來源改過時不合併，只能關閉")
    func save_合併來源已改過_不合併並只能關閉() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let service = OrderEditStoreTestSupport.makeOrderService(environment)
            let primary = OrderEditStoreTestSupport.makeOrder()
            let secondary = LedgerOrder.fixture(id: "A0002", customer: primary.customer)
            let changedSecondary = LedgerOrder.fixture(
                id: "A0002",
                customer: primary.customer,
                chargedAmount: 700
            )
            try await service.upsertOrders([primary, secondary])
            let seed = OrderEditSeed.Merge(
                primaryId: "A0001",
                secondaryId: "A0002",
                keptPhotoHashes: []
            )
            let handle = await OrderEditStoreTestSupport.openForm(seed, in: environment)
            try await service.saveOrder(changedSecondary, secondary)

            // When
            handle.host.send(Intent.SaveTapped.shared)
            await handle.host.waitUntil { $0.phase == .sourcesChanged }
            let outputsBeforeClosing = handle.host.takeOutputs()
            handle.host.send(Intent.CancelTapped.shared)

            // Then
            let orders = try await service.fetchOrders().sorted { $0.id < $1.id }
            #expect(outputsBeforeClosing == [])
            #expect(handle.host.takeOutputs() == [.closed])
            #expect(orders == [primary, changedSecondary])
            #expect(handle.close().isEmpty)
        }
    }
}

// MARK: - Nested Types

private extension OrderEditStoreFactoryConflictTests {

    /// 送給共用 Store 的意圖
    typealias Intent = SharedPresentation.orderedit.OrderEditIntent

    /// 開啟表單的方式
    typealias OrderEditSeed = SharedPresentation.orderedit.OrderEditSeed
}

// MARK: - Computed Properties

private extension OrderEditViewState.Phase {

    /// 是否為訂單已在別處更新的階段
    var isConflict: Bool {
        switch self {
        case .conflict:
            true

        case .loading, .editing, .saving, .saved, .closed, .missing, .loadFailed, .deleted,
                .sourcesChanged:
            false
        }
    }
}

// MARK: - Private Method

private extension OrderEditStoreFactoryConflictTests {

    /// 開啟訂單 `A0001` 的編輯表單
    ///
    /// - Parameter environment: 共用物件
    /// - Returns: 可以編輯的表單
    func openExistingForm(
        in environment: KotlinReference<SharedEnvironment>
    ) async -> OrderEditStoreFactory.Handle {
        await OrderEditStoreTestSupport.openForm(
            OrderEditSeed.Existing(orderId: "A0001"),
            in: environment
        )
    }
}
