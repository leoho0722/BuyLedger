//
//  OrderEditPhotoImportTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Foundation
import PhotosUI
import SwiftUI
import Testing

@testable import BuyLedger

/// 訂單表單匯入、移除與儲存照片的單元測試，照片檔與資料庫都是真的
///
/// - Note: 狀態或輸出沒有出現時以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.hangLimit))
struct OrderEditPhotoImportTests {

    // MARK: - Properties

    /// 遺失照片的測試使用的訂單照片，依顯示順序
    private let originalPhotos = ["第一張", "第二張"].map { Data($0.utf8) }

    /// 編輯 `OrderEditStoreTestSupport.makeOrder` 建立的訂單
    private let existingOrder = OrderEditSeed.Existing(orderId: "A0001")

    // spectra-scenario: order-photo-attachments / Normalization failure counts as skipped
    /// 驗證匯入的照片依選取順序接在最後並記下失敗張數，儲存後照片存進訂單，顯示用的檔案位置都讀得到
    ///
    /// - Throws: 建立資料庫、寫入照片、讀寫訂單或關閉資料庫失敗時丟出錯誤
    @Test("匯入的照片可以顯示，儲存後存進訂單")
    func importedIntent_匯入後儲存_照片存進訂單() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let access = OrderEditStoreTestSupport.makeOrderAccess(environment)
            let contents = ["第一張", "第二張", "第三張"].map { Data($0.utf8) }
            try await access.putOrder(
                OrderEditStoreTestSupport.makeOrder(photos: [contents[0]])
            )
            let staged = try zip(["B", "C"], contents.dropFirst()).map { id, content in
                try OrderEditStoreTestSupport.makeStagedPhoto(
                    id: id,
                    content: content,
                    in: environment
                )
            }
            let seed = OrderEditSeed.Existing(orderId: "A0001")
            let handle = await OrderEditStoreTestSupport.openForm(seed, in: environment)
            let loader = OrderPhotoLoader.live(
                photosDirectory: OrderEditStoreTestSupport.photosDirectory(of: environment)
            )

            // When
            handle.host.send(PhotoImportResult(photos: staged, failedCount: 1).importedIntent)
            let gallery = handle.host.viewState.editor?.photos
            var displayedContents: [Data] = []
            for photo in gallery?.photos ?? [] {
                displayedContents.append(try await loader.load(photo.reference))
            }
            handle.host.send(Intent.SaveTapped.shared)
            let outputs = await handle.host.waitForOutputs()

            // Then
            let savedContents = try await access.fetchOrderPhotos("A0001")
            #expect(gallery?.photos.map(\.id) == [contents[0].sha256, "B", "C"])
            #expect(
                gallery?.photos.map(\.reference.path)
                    == [contents[0].sha256] + staged.map(\.path)
            )
            #expect(gallery?.remainingCount == 2)
            #expect(gallery?.failedImportCount == 1)
            #expect(displayedContents == contents)
            #expect(outputs == [.orderUpdated(orderID: "A0001")])
            #expect(savedContents == contents)
            #expect(existingPaths(of: staged) == [])
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證開始匯入後照片區段顯示匯入中而且不能儲存，匯入完成後才恢復，全部失敗也算完成
    ///
    /// - Throws: 建立資料庫、寫入訂單或關閉資料庫失敗時丟出錯誤
    @Test("照片匯入途中不能儲存")
    func photoImportStarted_匯入途中_完成後才能儲存() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let access = OrderEditStoreTestSupport.makeOrderAccess(environment)
            try await access.putOrder(OrderEditStoreTestSupport.makeOrder())
            let seed = OrderEditSeed.Existing(orderId: "A0001")
            let handle = await OrderEditStoreTestSupport.openForm(seed, in: environment)
            let canSaveBeforeImport = handle.host.viewState.canSave

            // When
            handle.host.send(Intent.PhotoImportStarted.shared)
            let importing = handle.host.viewState
            handle.host.send(PhotoImportResult(photos: [], failedCount: 2).importedIntent)
            let finished = handle.host.viewState

            // Then
            #expect(canSaveBeforeImport)
            #expect(importing.editor?.photos.isImporting == true)
            #expect(!importing.canSave)
            #expect(finished.editor?.photos.isImporting == false)
            #expect(finished.editor?.photos.failedImportCount == 2)
            #expect(finished.canSave)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證選取的項目原樣交給匯入服務，表單先收到開始、服務完成後才收到結果
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("選取照片後先通知開始，再交出匯入結果")
    func startImport_選取兩張照片_先通知開始再交出結果() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let items = ["A", "B"].map { PhotosPickerItem(itemIdentifier: $0) }
            let receivedItems = LockedValue<[PhotosPickerItem]>([])
            let photoService = PhotoService(
                importPhotos: { items in
                    receivedItems.withValue { $0 += items }
                    return PhotoImportResult(photos: [], failedCount: 2)
                },
                discardStagedPhotos: { _ in }
            )
            let seed = OrderEditSeed.New(campaignName: nil)
            let handle = await OrderEditStoreTestSupport.openForm(seed, in: environment)

            // When
            let task = photoService.startImport(of: items, to: handle.host)
            let started = handle.host.viewState.editor?.photos
            await task.value

            // Then
            let finished = handle.host.viewState.editor?.photos
            #expect(started?.isImporting == true)
            #expect(started?.failedImportCount == 0)
            #expect(finished?.isImporting == false)
            #expect(finished?.failedImportCount == 2)
            #expect(receivedItems.value == items)
            #expect(handle.close().isEmpty)
        }
    }

    // spectra-scenario: order-photo-attachments / Cancelling while photos are being added
    /// 驗證照片處理途中取消並關閉表單後，這一批完成時刪除暫存檔，不再交給表單
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("照片處理途中關閉表單，完成後刪除暫存檔")
    func startImport_處理途中關閉表單_完成後刪除暫存檔() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let importFinished = Signal()
            let discardedPaths = LockedValue<[String]>([])
            let photos = ["A", "B"].map { StagedPhoto(id: $0, path: "/staging/\($0).jpg") }
            let photoService = PhotoService(
                importPhotos: { _ in
                    await importFinished.wait()
                    return PhotoImportResult(photos: photos, failedCount: 0)
                },
                discardStagedPhotos: { paths in
                    discardedPaths.withValue { $0 += paths }
                }
            )
            let seed = OrderEditSeed.New(campaignName: nil)
            let handle = await OrderEditStoreTestSupport.openForm(seed, in: environment)
            let task = photoService.startImport(
                of: [PhotosPickerItem(itemIdentifier: "A"), PhotosPickerItem(itemIdentifier: "B")],
                to: handle.host
            )

            // When
            handle.host.send(Intent.CancelTapped.shared)
            let outputs = handle.close()
            importFinished.send()
            await task.value

            // Then
            #expect(outputs == [.closed])
            #expect(discardedPaths.value == photos.map(\.path))
        }
    }

    // spectra-scenario: order-photo-attachments / Opening the edit form of an order with a missing photo
    /// 驗證第二張照片的檔案不見時表單仍列出兩張照片，只有第一張讀得出來
    ///
    /// - Throws: 建立資料庫、寫入訂單、刪除照片檔或關閉資料庫失敗時丟出錯誤
    @Test("照片檔不見時表單仍列出全部照片")
    func openForm_第二張照片檔不見_列出兩張而且只讀得出第一張() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await makeOrderMissingSecondPhoto(in: environment)
            let loader = OrderPhotoLoader.live(
                photosDirectory: OrderEditStoreTestSupport.photosDirectory(of: environment)
            )

            // When
            let handle = await OrderEditStoreTestSupport.openForm(existingOrder, in: environment)
            let references = handle.host.viewState.editor?.photos.photos.map(\.reference) ?? []

            // Then
            try #require(references.map(\.sha256) == originalPhotos.map(\.sha256))
            #expect(try await loader.load(references[0]) == originalPhotos[0])
            await #expect(throws: PhotoLoadError.unreadable) {
                try await loader.load(references[1])
            }
            #expect(handle.close().isEmpty)
        }
    }

    // spectra-scenario: order-photo-attachments / Adding a photo to an order with a missing photo
    /// 驗證第二張照片的檔案不見時，加入一張照片仍可儲存，三張照片都在，第二張仍然遺失
    ///
    /// - Throws: 建立資料庫、讀寫訂單、刪除照片檔或關閉資料庫失敗時丟出錯誤
    @Test("照片檔不見時仍可加入照片並儲存")
    func saveTapped_照片檔不見時加入照片_三張都保留() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await makeOrderMissingSecondPhoto(in: environment)
            let added = Data("第三張".utf8)
            let staged = try OrderEditStoreTestSupport.makeStagedPhoto(
                id: "C",
                content: added,
                in: environment
            )
            let handle = await OrderEditStoreTestSupport.openForm(existingOrder, in: environment)

            // When
            handle.host.send(PhotoImportResult(photos: [staged], failedCount: 0).importedIntent)
            handle.host.send(Intent.SaveTapped.shared)
            let outputs = await handle.host.waitForOutputs()

            // Then
            let reopened = await OrderEditStoreTestSupport.openForm(existingOrder, in: environment)
            let savedHashes = reopened.host.viewState.editor?.photos.photos.map(\.reference.sha256)
            #expect(outputs == [.orderUpdated(orderID: "A0001")])
            #expect(savedHashes == (originalPhotos + [added]).map(\.sha256))
            #expect(try await missingPhotoHashes(in: environment) == [originalPhotos[1].sha256])
            #expect(handle.close().isEmpty)
            #expect(reopened.close().isEmpty)
        }
    }

    // spectra-scenario: order-photo-attachments / Deleting a missing photo while editing
    /// 驗證刪除遺失的照片後可以儲存，訂單只留下另一張照片，不再有遺失的照片
    ///
    /// - Throws: 建立資料庫、讀寫訂單、刪除照片檔或關閉資料庫失敗時丟出錯誤
    @Test("刪除遺失的照片後不再有遺失的照片")
    func photoRemoved_遺失的照片_儲存後沒有遺失的照片() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await makeOrderMissingSecondPhoto(in: environment)
            let missingHashesBeforeRemoval = try await missingPhotoHashes(in: environment)
            let handle = await OrderEditStoreTestSupport.openForm(existingOrder, in: environment)

            // When
            handle.host.send(Intent.PhotoRemoved(photoId: originalPhotos[1].sha256))
            handle.host.send(Intent.SaveTapped.shared)
            let outputs = await handle.host.waitForOutputs()

            // Then
            let access = OrderEditStoreTestSupport.makeOrderAccess(environment)
            #expect(missingHashesBeforeRemoval == [originalPhotos[1].sha256])
            #expect(outputs == [.orderUpdated(orderID: "A0001")])
            #expect(try await access.fetchOrderPhotos("A0001") == [originalPhotos[0]])
            #expect(try await missingPhotoHashes(in: environment) == [])
            #expect(handle.close().isEmpty)
        }
    }

    // spectra-scenario: order-photo-attachments / Cap is enforced at 5 photos / boundary cases for the photo cap
    /// 驗證空白表單匯入剛好五張時全部依序加入，沒有刪除任何暫存檔
    ///
    /// - Throws: 建立資料庫、寫入照片或關閉資料庫失敗時丟出錯誤
    @Test("空白表單匯入五張照片全部加入")
    func importedIntent_空白表單匯入五張_全部加入() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let staged = try (1...5).map { index in
                try OrderEditStoreTestSupport.makeStagedPhoto(
                    id: "P\(index)",
                    content: Data("照片 \(index)".utf8),
                    in: environment
                )
            }
            let seed = OrderEditSeed.New(campaignName: nil)
            let handle = await OrderEditStoreTestSupport.openForm(seed, in: environment)

            // When
            handle.host.send(PhotoImportResult(photos: staged, failedCount: 0).importedIntent)
            let gallery = handle.host.viewState.editor?.photos
            try await environment.object.waitForCommits()

            // Then
            #expect(gallery?.photos.map(\.id) == ["P1", "P2", "P3", "P4", "P5"])
            #expect(gallery?.remainingCount == 0)
            #expect(existingPaths(of: staged) == staged.map(\.path))
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證超過張數上限的照片不加入並刪除，移除剛匯入的照片時也刪除它的暫存檔，捨棄後立刻關閉仍刪除其餘的
    ///
    /// - Throws: 建立資料庫、寫入照片或關閉資料庫失敗時丟出錯誤
    @Test("放不下、移除與捨棄的照片都刪除暫存檔")
    func importedIntent_超過上限後移除與捨棄_刪除暫存檔() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let staged = try (1...6).map { index in
                try OrderEditStoreTestSupport.makeStagedPhoto(
                    id: "P\(index)",
                    content: Data("照片 \(index)".utf8),
                    in: environment
                )
            }
            let paths = staged.map(\.path)
            let seed = OrderEditSeed.New(campaignName: nil)
            let handle = await OrderEditStoreTestSupport.openForm(seed, in: environment)

            // When
            handle.host.send(PhotoImportResult(photos: staged, failedCount: 0).importedIntent)
            let gallery = handle.host.viewState.editor?.photos
            try await environment.object.waitForCommits()
            let pathsAfterImport = existingPaths(of: staged)
            handle.host.send(Intent.PhotoRemoved(photoId: "P1"))
            try await environment.object.waitForCommits()
            let pathsAfterRemoval = existingPaths(of: staged)
            handle.host.send(Intent.CancelTapped.shared)
            handle.host.send(Intent.DiscardConfirmed.shared)
            let outputs = handle.close()
            try await environment.object.waitForCommits()

            // Then
            #expect(gallery?.photos.map(\.id) == ["P1", "P2", "P3", "P4", "P5"])
            #expect(gallery?.remainingCount == 0)
            #expect(pathsAfterImport == Array(paths[0...4]))
            #expect(pathsAfterRemoval == Array(paths[1...4]))
            #expect(outputs == [.closed])
            #expect(existingPaths(of: staged) == [])
        }
    }

    /// 驗證移除已存檔的照片後儲存，訂單只留下其他照片，不要求刪除暫存檔
    ///
    /// - Throws: 建立資料庫、讀寫訂單或關閉資料庫失敗時丟出錯誤，照片不存在時由 `#require` 丟出
    @Test("移除已存檔的照片後儲存")
    func photoRemoved_已存檔的照片_儲存後只留下其他照片() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let access = OrderEditStoreTestSupport.makeOrderAccess(environment)
            let contents = ["第一張", "第二張"].map { Data($0.utf8) }
            try await access.putOrder(OrderEditStoreTestSupport.makeOrder(photos: contents))
            let seed = OrderEditSeed.Existing(orderId: "A0001")
            let handle = await OrderEditStoreTestSupport.openForm(seed, in: environment)
            let photo = try #require(handle.host.viewState.editor?.photos.photos.first)

            // When
            handle.host.send(Intent.PhotoRemoved(photoId: photo.id))
            let isDirty = handle.host.viewState.editor?.flags.isDirty
            let outputsAfterRemoval = handle.host.takeOutputs()
            handle.host.send(Intent.SaveTapped.shared)
            let outputs = await handle.host.waitForOutputs()

            // Then
            let savedContents = try await access.fetchOrderPhotos("A0001")
            #expect(isDirty == true)
            #expect(outputsAfterRemoval == [])
            #expect(outputs == [.orderUpdated(orderID: "A0001")])
            #expect(savedContents == [contents[1]])
            #expect(handle.close().isEmpty)
        }
    }
}

// MARK: - Private Method

private extension OrderEditPhotoImportTests {

    /// 列出檔案還在的暫存檔
    ///
    /// - Parameter photos: 要檢查的照片暫存檔
    /// - Returns: 還在的檔案的完整路徑，依傳入的順序
    func existingPaths(of photos: [StagedPhoto]) -> [String] {
        photos.map(\.path).filter { FileManager.default.fileExists(atPath: $0) }
    }

    /// 建立有兩張照片的訂單 `A0001`，再刪除第二張照片的檔案
    ///
    /// - Parameter environment: 共用物件
    /// - Throws: 寫入訂單或刪除檔案失敗時丟出錯誤
    func makeOrderMissingSecondPhoto(
        in environment: KotlinReference<SharedEnvironment>
    ) async throws {
        let access = OrderEditStoreTestSupport.makeOrderAccess(environment)
        try await access.putOrder(OrderEditStoreTestSupport.makeOrder(photos: originalPhotos))
        try FileManager.default.removeItem(
            at: OrderEditStoreTestSupport.photosDirectory(of: environment)
                .appending(path: originalPhotos[1].sha256)
        )
    }

    /// 列出訂單引用而遺失或毀損的照片
    ///
    /// - Parameter environment: 共用物件
    /// - Returns: 遺失照片的雜湊，每筆引用一個
    /// - Throws: 讀取資料庫或檢查照片失敗時丟出 `SharedLedgerError`
    func missingPhotoHashes(
        in environment: KotlinReference<SharedEnvironment>
    ) async throws(SharedLedgerError) -> [String] {
        let reader = SharedLedgerReader(
            inspector: KotlinReference(environment.object.ledgerInspector())
        )
        return try await reader.damagedPhotos(in: try await reader.takeSnapshot()).map(\.sha256)
    }
}

// MARK: - Nested Types

private extension OrderEditPhotoImportTests {

    /// 送給共用 Store 的意圖
    typealias Intent = SharedPresentation.orderedit.OrderEditIntent

    /// 開啟表單的方式
    typealias OrderEditSeed = SharedPresentation.orderedit.OrderEditSeed
}
