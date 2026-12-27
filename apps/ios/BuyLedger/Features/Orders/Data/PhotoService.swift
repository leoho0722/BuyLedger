//
//  PhotoService.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/28.
//

import PhotosUI
import SwiftUI

/// 從 `PhotosPicker` 選取的項目匯入照片
///
/// 交給訂單表單之後的暫存檔由表單的共用 Store 刪除，這裡只刪除沒有交出去的
struct PhotoService: Sendable {

    // MARK: - Properties

    /// 載入選取的照片，正規化後寫成暫存檔
    ///
    /// - Parameter items: 使用者由 `PhotosPicker` 選取的項目
    /// - Returns: 寫好的暫存檔與失敗張數
    let importPhotos: ImportPhotos

    /// 刪除匯入完成時表單已經關閉、沒有交出去的暫存檔
    ///
    /// - Parameter paths: 暫存檔的完整路徑
    let discardStagedPhotos: DiscardStagedPhotos
}

// MARK: - Nested Types

extension PhotoService {

    /// `importPhotos` 的函式型別
    typealias ImportPhotos = @Sendable (_ items: [PhotosPickerItem]) async -> PhotoImportResult

    /// `discardStagedPhotos` 的函式型別
    typealias DiscardStagedPhotos = @Sendable (_ paths: [String]) async -> Void
}

// MARK: - Internal Method

extension PhotoService {

    /// 建立正式使用的一份
    ///
    /// - Parameter writer: 正規化照片並寫進暫存目錄
    /// - Returns: 逐張載入選取項目的照片操作
    static func live(writer: StagedPhotoWriter) -> Self {
        Self(
            importPhotos: { items in
                await writer.stage(items) { item in
                    try await item.loadTransferable(type: Data.self)
                }
            },
            discardStagedPhotos: { paths in
                await writer.discard(paths: paths)
            }
        )
    }

    #if DEBUG

    /// Preview 不載入系統照片，只回傳空的匯入結果
    static var previewValue: Self {
        assert(
            RuntimeEnvironment.allowsPreviewStub,
            "PhotoService.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(
            importPhotos: { _ in
                PhotoImportResult(photos: [], failedCount: 0)
            },
            discardStagedPhotos: { _ in
            }
        )
    }

    #endif
}
