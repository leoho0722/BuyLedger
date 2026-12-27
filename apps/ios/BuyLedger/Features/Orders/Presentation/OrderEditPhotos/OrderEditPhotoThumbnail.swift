//
//  OrderEditPhotoThumbnail.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import LeoKit
import SwiftUI

/// 訂單表單裡可以點開與刪除的照片縮圖
struct OrderEditPhotoThumbnail: View {

    // MARK: - Properties

    /// 要顯示的照片
    let photo: OrderEditPhoto

    /// 照片在訂單裡的位置，從 0 起算
    let index: Int

    /// 讀取並核對照片
    let loader: OrderPhotoLoader

    /// 點擊縮圖
    let onTap: () -> Void

    /// 點擊刪除
    let onDelete: () -> Void

    // MARK: - Body

    /// 讀取中顯示進度；讀不到時仍可以點開與刪除
    var body: some View {
        OrderPhotoContainer(reference: photo.reference, loader: loader) { phase in
            switch phase {
            case .loading:
                loadingTile

            case .loaded(let content):
                thumbnail(content)

            case .failed:
                thumbnail(Data())
            }
        }
    }
}

// MARK: - Private Views

private extension OrderEditPhotoThumbnail {

    /// 讀取中的格子，大小和縮圖相同
    var loadingTile: some View {
        LKShape.md
            .fill(LKColor.bgSubtle)
            .overlay {
                ProgressView()
            }
            .frame(width: Layout.size, height: Layout.size)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("common.action.label.loading")
    }

    /// 縮圖與刪除鈕；內容無法解碼時由縮圖元件顯示無法顯示的圖示
    ///
    /// - Parameter content: 照片的內容，讀不到時為空資料
    /// - Returns: 可以點開與刪除的縮圖
    func thumbnail(_ content: Data) -> some View {
        BLPhotoThumbnail(
            accessibilityID: BLAccessibilityID.OrderEdit.photoThumbnail(index: index),
            deleteAccessibilityID: BLAccessibilityID.OrderEdit.photoDeleteButton(index: index),
            imageData: content,
            onTap: onTap,
            size: Layout.size,
            onDelete: onDelete
        )
    }
}

// MARK: - Nested Types

private extension OrderEditPhotoThumbnail {

    /// 縮圖的版面常數
    enum Layout {

        /// 縮圖的寬與高
        static let size: CGFloat = 72
    }
}

// MARK: - Preview

#if DEBUG

#Preview("無法顯示的照片") {
    OrderEditPhotoThumbnail(
        photo: OrderEditPhoto(
            id: "photo-1",
            reference: OrderPhotoReference(savedPhotoHash: "sample", orderID: nil)
        ),
        index: 0,
        loader: .fixed(),
        onTap: {},
        onDelete: {}
    )
}

#endif
