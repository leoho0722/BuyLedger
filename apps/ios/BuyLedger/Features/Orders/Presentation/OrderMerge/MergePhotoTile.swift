//
//  MergePhotoTile.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/9.
//

import LeoKit
import SwiftUI

/// 合併照片挑選的單格縮圖、選取外框與勾號
struct MergePhotoTile<PhotoContent: View>: View {

    // MARK: - Properties

    /// 勾號與照片邊緣的距離，隨字級縮放
    @ScaledMetric(relativeTo: .title3) private var indicatorPadding: CGFloat = 6

    /// 照片格的最小邊長，隨字級縮放
    @ScaledMetric private var photoSize: CGFloat = 96

    /// 照片在合併清單中的位置
    let index: Int

    /// 目前是否保留這張照片
    let isSelected: Bool

    /// 切換這張照片的保留狀態
    let onToggle: () -> Void

    /// 建立填滿照片格的照片
    @ViewBuilder let photoContent: () -> PhotoContent

    // MARK: - Body

    /// 可點選的照片格，選取意圖由父層處理
    var body: some View {
        Button(action: onToggle) {
            cellContent
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            isSelected ? "orders.general.label.doNotKeepPhoto" : "orders.general.label.keepPhoto"
        )
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(BLAccessibilityID.OrderMerge.photoCell(index: index))
    }
}

// MARK: - Private Views

private extension MergePhotoTile {

    /// 照片與右上角勾號；選取時以主色描邊，未選取時降低照片透明度
    var cellContent: some View {
        ZStack(alignment: .topTrailing) {
            photoContent()
                .frame(minWidth: photoSize, minHeight: photoSize)
                .aspectRatio(1, contentMode: .fill)
                .clipShape(LKShape.md)
                .overlay {
                    LKShape.md
                        .strokeBorder(
                            isSelected ? LKColor.brand : Color.clear,
                            lineWidth: LKSize.focusRingW
                        )
                }
                .opacity(isSelected ? 1 : LKOpacity.opacityDisabled)

            selectionIndicator
        }
        .contentShape(LKShape.md)
    }

    /// 選取勾號，文字標籤已承載語意
    var selectionIndicator: some View {
        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
            .padding(indicatorPadding)
            .symbolRenderingMode(.palette)
            // 選取時是主色圓底上的勾號，未選取時是疊在照片上的白色圓框
            .foregroundStyle(
                isSelected ? LKColor.textOnBrand : .white,
                isSelected ? LKColor.brand : LKColor.bgScrim
            )
            // 勾號固定使用一般字重
            .font(LKFont.title3.weight(.regular))
            .accessibilityHidden(true)
    }
}

// MARK: - Preview

#Preview("合併照片格") {
    MergePhotoTile(index: 0, isSelected: true, onToggle: {}) {
        LKColor.brand
    }
}
