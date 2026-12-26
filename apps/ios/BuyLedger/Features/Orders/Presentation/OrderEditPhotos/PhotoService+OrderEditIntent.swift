//
//  PhotoService+OrderEditIntent.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import PhotosUI
import SwiftUI

// MARK: - Internal Method

extension PhotoService {

    /// 匯入選取的照片並交給訂單表單，開始與結束都通知，處理途中不能儲存
    ///
    /// 區段捲離畫面後匯入要繼續，所以不跟著畫面取消。表單關閉之後才完成時，已經沒有人接收結果，直接刪除這一批的暫存檔
    ///
    /// - Parameters:
    ///   - items: 使用者選取的項目
    ///   - host: 訂單表單共用 Store 的宿主
    /// - Returns: 匯入的工作
    @MainActor
    @discardableResult
    func startImport(
        of items: [PhotosPickerItem],
        to host: OrderEditStoreFactory.Host
    ) -> Task<Void, Never> {
        host.send(SharedPresentation.orderedit.OrderEditIntent.PhotoImportStarted.shared)
        return Task {
            let result = await importPhotos(items)
            guard !host.isClosed else {
                await discardStagedPhotos(result.photos.map(\.path))
                return
            }
            host.send(result.importedIntent)
        }
    }
}
