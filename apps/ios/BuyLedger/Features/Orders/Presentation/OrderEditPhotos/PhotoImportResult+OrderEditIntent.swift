//
//  PhotoImportResult+OrderEditIntent.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

// MARK: - Computed Properties

extension PhotoImportResult {

    /// 把匯入結果交給訂單表單的意圖；放不下的照片由表單以輸出要求刪除
    var importedIntent: any SharedPresentation.orderedit.OrderEditIntent {
        SharedPresentation.orderedit.OrderEditIntent.PhotosImported(
            photos: photos.map {
                SharedPresentation.orderedit.OrderPickedPhoto(id: $0.id, path: $0.path)
            },
            failedCount: Int32(clamping: failedCount)
        )
    }
}
