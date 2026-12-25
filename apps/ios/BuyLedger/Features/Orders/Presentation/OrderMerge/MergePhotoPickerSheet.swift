//
//  MergePhotoPickerSheet.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/6/6.
//

import LeoKit
import SwiftUI

/// 合併照片挑選畫面，最多保留指定上限的照片
struct MergePhotoPickerSheet<PhotoContent: View>: View {

    // MARK: - Properties

    /// 縮圖格的最小欄寬，隨字級縮放
    @ScaledMetric private var photoSize: CGFloat = 96

    /// 可以保留的照片與上限
    let selection: OrderMergePhotoSelection

    /// 切換指定位置的照片是否保留
    let onToggle: (_ index: Int) -> Void

    /// 建立填滿照片格的照片，讀取方式由呼叫端決定
    @ViewBuilder let photoContent: (_ photo: OrderMergePhotoSelection.Photo) -> PhotoContent

    // MARK: - Body

    /// 照片挑選步驟的骨架，包含說明與縮圖格
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LKSpacing.spacing12) {
                instructions

                photoGrid
            }
            .padding(LKSpacing.spacing16)
        }
    }
}

// MARK: - Private Views

private extension MergePhotoPickerSheet {

    /// 照片總數、上限與目前保留數量的說明
    var instructions: some View {
        Text(selection.message)
            .font(LKFont.footnote)
            .foregroundStyle(LKColor.textSecondary)
    }

    /// 照片清單在此步驟維持固定順序，以位置識別每格
    var photoGrid: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: photoSize), spacing: LKSpacing.spacing8)],
            spacing: LKSpacing.spacing8
        ) {
            ForEach(Array(selection.photos.enumerated()), id: \.offset) { index, photo in
                MergePhotoTile(
                    index: index,
                    isSelected: photo.isSelected,
                    onToggle: {
                        onToggle(index)
                    }
                ) {
                    photoContent(photo)
                }
            }
        }
    }
}

// MARK: - Preview

#Preview("合併照片挑選") {
    MergePhotoPickerSheet(
        selection: OrderMergePhotoSelection(
            photos: (0..<7).map {
                OrderMergePhotoSelection.Photo(
                    orderID: "BL-2604-016",
                    sha256: "sample-\($0)",
                    isSelected: $0 < 5
                )
            },
            maximumCount: 5
        ),
        onToggle: { _ in }
    ) { _ in
        LKColor.brand
    }
}
