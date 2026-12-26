//
//  OrderEditPhoto.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 訂單表單裡的一張照片
struct OrderEditPhoto: Equatable, Identifiable, Sendable {

    // MARK: - Properties

    /// 這張照片在表單裡的識別碼
    let id: String

    /// 照片檔的位置與雜湊
    let reference: OrderPhotoReference
}

// MARK: - Init

extension OrderEditPhoto {

    /// 由共用模組的照片建立
    ///
    /// - Parameters:
    ///   - photo: 共用模組的照片
    ///   - orderID: 已存檔的照片所屬的訂單編號，讀不到照片時用它要求補回
    init(_ photo: any SharedPresentation.orderedit.OrderEditPhoto, orderID: String?) {
        switch photo.sealedType() {
        case .saved(let saved):
            self.init(
                id: saved.value.id,
                reference: OrderPhotoReference(
                    savedPhotoHash: saved.value.sha256,
                    orderID: orderID
                )
            )

        case .staged(let staged):
            self.init(
                id: staged.value.id,
                reference: OrderPhotoReference(stagedPhotoPath: staged.value.path)
            )
        }
    }
}
