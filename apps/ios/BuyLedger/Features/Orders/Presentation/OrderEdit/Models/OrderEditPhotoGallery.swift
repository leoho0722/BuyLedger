//
//  OrderEditPhotoGallery.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 訂單表單的照片區段
struct OrderEditPhotoGallery: Equatable, Sendable {

    // MARK: - Properties

    /// 目前的照片，順序和訂單相同
    var photos: [OrderEditPhoto]

    /// 一張訂單的照片張數上限
    var maximumCount: Int

    /// 還可以加入的張數
    var remainingCount: Int

    /// 最近一批匯入失敗的張數
    var failedImportCount: Int

    /// 還原草稿時已經不在的張數
    var unavailableCount: Int

    /// 是否還在處理挑選的照片，處理完之前不能儲存
    var isImporting: Bool
}

// MARK: - Init

extension OrderEditPhotoGallery {

    /// 由共用模組的照片區段建立
    ///
    /// - Parameters:
    ///   - section: 共用模組的照片區段
    ///   - orderID: 已存檔的照片所屬的訂單編號
    init(_ section: SharedPresentation.orderedit.OrderEditPhotoSection, orderID: String?) {
        self.init(
            photos: section.photos.map { OrderEditPhoto($0, orderID: orderID) },
            maximumCount: Int(section.maximumCount),
            remainingCount: Int(section.remainingCount),
            failedImportCount: Int(section.failedImportCount),
            unavailableCount: Int(section.unavailableCount),
            isImporting: section.isImporting
        )
    }
}

// MARK: - Computed Properties

#if DEBUG

extension OrderEditPhotoGallery {

    /// Preview 與測試使用的沒有照片的區段
    static var sample: Self {
        Self(
            photos: [],
            maximumCount: 5,
            remainingCount: 5,
            failedImportCount: 0,
            unavailableCount: 0,
            isImporting: false
        )
    }
}

#endif
