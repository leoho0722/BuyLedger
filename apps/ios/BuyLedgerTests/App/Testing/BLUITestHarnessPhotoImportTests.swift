//
//  BLUITestHarnessPhotoImportTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Foundation
import PhotosUI
import SwiftUI
import Testing
import UIKit

@testable import BuyLedger

#if DEBUG

/// UI 測試模式匯入照片的單元測試，照片檔與訂單表單的共用 Store 都是真的
///
/// - Note: 狀態沒有出現時以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.hangLimit))
struct BLUITestHarnessPhotoImportTests {

    // spectra-scenario: ui-test-launch-harness / Photo import does not read the picked items
    /// 驗證挑選兩張照片時，兩張內建圖片寫進暫存目錄並加進表單，不呼叫讀取挑選項目的正式匯入
    ///
    /// - Throws: 建立或關閉共用資料庫、讀取暫存檔失敗時丟出錯誤
    @Test("UI 測試模式以內建圖片代替挑選的照片")
    func photoService_UI測試模式挑選兩張_加入兩張內建圖片() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let liveImportCount = LockedValue(0)
            let liveService = PhotoService(
                importPhotos: { _ in
                    liveImportCount.withValue { $0 += 1 }
                    return PhotoImportResult(photos: [], failedCount: 0)
                },
                discardStagedPhotos: { _ in }
            )
            let identifiers = UUIDSequence()
            let configuration = BLUITestConfiguration(arguments: ["-BLUITest"])
            let photoService = BLUITestHarness(configuration: configuration).photoService(
                replacing: liveService,
                writer: StagedPhotoWriter(
                    environment: environment.object,
                    makeUUID: { identifiers.next() }
                )
            )
            let seed = SharedPresentation.orderedit.OrderEditSeed.New(campaignName: nil)
            let handle = await OrderEditTestLedger(environment: environment).openForm(seed)
            // 沒有內容的項目：讀取它們只會得到匯入失敗
            let items = ["A", "B"].map { PhotosPickerItem(itemIdentifier: $0) }

            // When
            await photoService.startImport(of: items, to: handle.host).value

            // Then
            let gallery = handle.host.viewState.editor?.photos
            let photos = gallery?.photos ?? []
            let paths = photos.map(\.reference.path)
            let images = try paths.map { UIImage(data: try Data(contentsOf: URL(filePath: $0))) }
            let stagingPath = OrderEditTestLedger(environment: environment)
                .photoStagingDirectory.path
            #expect(liveImportCount.value == 0)
            #expect(gallery?.failedImportCount == 0)
            #expect(photos.map(\.id) == [UUID(0).uuidString, UUID(1).uuidString])
            #expect(
                paths.map { URL(filePath: $0).deletingLastPathComponent().path }
                    == [stagingPath, stagingPath]
            )
            #expect(images.map { $0 != nil } == [true, true])
            #expect(handle.close().isEmpty)
        }
    }
}

#endif
