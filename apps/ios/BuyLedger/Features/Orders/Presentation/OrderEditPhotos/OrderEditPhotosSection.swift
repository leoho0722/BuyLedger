//
//  OrderEditPhotosSection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/8.
//

import BuyLedgerSharedPresentation
import LeoKit
import PhotosUI
import SwiftUI

/// 訂單照片的縮圖、匯入提示與選取入口
struct OrderEditPhotosSection: View {

    // MARK: - Properties

    /// 系統照片選擇器的選取，交給匯入之後清空，下次開啟時沒有任何選取
    @State private var pickedItems: [PhotosPickerItem] = []

    /// 照片區段目前的內容
    let gallery: OrderEditPhotoGallery

    /// 讀取並核對照片
    let photoLoader: OrderPhotoLoader

    /// 把使用者的操作交給訂單表單的共用 Store
    let send: OrderEditStoreFactory.Send

    /// 選好照片，參數是選取的項目
    let onPhotosPicked: (_ items: [PhotosPickerItem]) -> Void

    /// 點擊縮圖，參數是照片的位置
    let onPhotoTapped: (_ index: Int) -> Void

    // MARK: - Body

    /// 組合照片內容、計數標題與說明
    var body: some View {
        Section {
            photoContent
        } header: {
            sectionHeader
        } footer: {
            sectionFooter
        }
    }
}

// MARK: - Private Views

private extension OrderEditPhotosSection {

    /// 照片縮圖、匯入的進度、無法使用的張數與新增入口
    @ViewBuilder
    var photoContent: some View {
        if !gallery.photos.isEmpty {
            thumbnails
        }

        if gallery.isImporting {
            importingRow
        }

        if gallery.unavailableCount > 0 {
            notice(
                LocalizedStringResource(
                    "orders.edit.message.photosUnavailableNotice",
                    defaultValue: "\(gallery.unavailableCount)"
                )
            )
        }

        if gallery.failedImportCount > 0 {
            notice(
                LocalizedStringResource(
                    "orders.edit.message.photoImportFailedNotice",
                    defaultValue: "\(gallery.failedImportCount)"
                )
            )
        }

        if gallery.remainingCount > 0 {
            PhotosPicker(
                selection: $pickedItems,
                maxSelectionCount: gallery.remainingCount,
                matching: .images
            ) {
                Label("orders.edit.label.addPhotos", systemImage: "photo.badge.plus")
            }
            .onChange(of: pickedItems) { _, items in
                guard !items.isEmpty else {
                    return
                }
                pickedItems = []
                onPhotosPicked(items)
            }
        }
    }

    /// 還在處理挑選的照片時的進度列
    var importingRow: some View {
        HStack(spacing: LKSpacing.spacing8) {
            ProgressView()

            Text("orders.edit.message.addingPhotos")
                .font(LKFont.subhead)
                .foregroundStyle(LKColor.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }

    /// 可左右捲動的照片縮圖
    var thumbnails: some View {
        ScrollView(.horizontal) {
            HStack(spacing: LKSpacing.spacing8) {
                ForEach(Array(gallery.photos.enumerated()), id: \.element.id) { index, photo in
                    OrderEditPhotoThumbnail(
                        photo: photo,
                        index: index,
                        loader: photoLoader,
                        onTap: {
                            onPhotoTapped(index)
                        },
                        onDelete: {
                            send(
                                SharedPresentation.orderedit.OrderEditIntent.PhotoRemoved(
                                    photoId: photo.id
                                )
                            )
                        }
                    )
                }
            }
            .padding(.vertical, LKSpacing.spacing2)
        }
        .scrollIndicators(.hidden)
    }

    /// 照片區段的目前張數與上限
    var sectionHeader: some View {
        Text(
            LocalizedStringResource(
                "orders.edit.label.orderPhotosCount",
                defaultValue: "\(gallery.photos.count)\(gallery.maximumCount)"
            )
        )
    }

    /// 照片容量與儲存方式說明
    var sectionFooter: some View {
        Text(
            LocalizedStringResource(
                "orders.edit.message.photoLimitNotice",
                defaultValue: "\(gallery.maximumCount)"
            )
        )
        .font(LKFont.footnote)
        .foregroundStyle(LKColor.textSecondary)
    }

    /// 帶警示圖示的說明列
    ///
    /// - Parameter message: 要顯示的說明
    /// - Returns: 警示圖示與說明
    func notice(_ message: LocalizedStringResource) -> some View {
        Label(message, systemImage: "exclamationmark.triangle")
            .font(LKFont.subhead)
            .foregroundStyle(LKColor.textSecondary)
    }
}

// MARK: - Preview

#if DEBUG

#Preview("沒有照片") {
    Form {
        OrderEditPhotosSection(
            gallery: .sample,
            photoLoader: OrderPhotoLoader(photosByHash: [:]),
            send: { _ in },
            onPhotosPicked: { _ in },
            onPhotoTapped: { _ in }
        )
    }
}

#Preview("正在加入照片") {
    let gallery: OrderEditPhotoGallery = {
        var gallery = OrderEditPhotoGallery.sample
        gallery.isImporting = true
        return gallery
    }()

    Form {
        OrderEditPhotosSection(
            gallery: gallery,
            photoLoader: OrderPhotoLoader(photosByHash: [:]),
            send: { _ in },
            onPhotosPicked: { _ in },
            onPhotoTapped: { _ in }
        )
    }
}

#Preview("照片讀不到，也有照片匯入失敗") {
    let gallery: OrderEditPhotoGallery = {
        var gallery = OrderEditPhotoGallery.sample
        gallery.photos = [
            OrderEditPhoto(
                id: "photo-1",
                reference: OrderPhotoReference(savedPhotoHash: "sample")
            ),
        ]
        gallery.failedImportCount = 2
        return gallery
    }()

    Form {
        OrderEditPhotosSection(
            gallery: gallery,
            photoLoader: OrderPhotoLoader(photosByHash: [:]),
            send: { _ in },
            onPhotosPicked: { _ in },
            onPhotoTapped: { _ in }
        )
    }
}

#endif
