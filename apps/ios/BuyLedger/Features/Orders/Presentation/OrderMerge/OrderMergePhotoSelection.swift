//
//  OrderMergePhotoSelection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 兩筆訂單的照片超過上限時，挑選保留照片的內容
struct OrderMergePhotoSelection: Equatable, Sendable {

    // MARK: - Properties

    /// 主訂單的照片在前、併入訂單的照片在後
    let photos: [Photo]

    /// 最多可以保留的張數
    let maximumCount: Int
}

// MARK: - Init

extension OrderMergePhotoSelection {

    /// 由共用模組的挑選步驟建立
    ///
    /// - Parameter step: 共用模組的挑選步驟
    init(_ step: SharedPresentation.ordermerge.OrderMergeStep.SelectPhotos) {
        self.init(
            photos: step.photos.map { photo in
                Photo(
                    orderID: photo.orderId,
                    sha256: photo.sha256,
                    isSelected: photo.isSelected
                )
            },
            maximumCount: Int(step.maximumCount)
        )
    }
}

// MARK: - Nested Types

extension OrderMergePhotoSelection {

    /// 一張可以保留的照片；兩筆訂單可能有相同的照片，以位置識別而不是雜湊
    struct Photo: Equatable, Sendable {

        /// 照片所屬訂單的編號，照片檔不在時依它補回
        let orderID: String

        /// 照片內容的雜湊，也是照片檔的檔名
        let sha256: String

        /// 是否保留
        let isSelected: Bool
    }
}

// MARK: - Computed Properties

extension OrderMergePhotoSelection {

    /// 目前保留的張數
    var selectedCount: Int {
        photos.count(where: \.isSelected)
    }

    /// 照片總數、上限與目前保留張數的說明
    var message: LocalizedStringResource {
        LocalizedStringResource(
            "orders.merge.message.photoLimitNotice",
            defaultValue: "\(photos.count)\(maximumCount)\(selectedCount)\(maximumCount)"
        )
    }
}
