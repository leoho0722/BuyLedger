//
//  OrderPhotoView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import LeoKit
import SwiftUI

/// 填滿可用範圍的訂單照片；讀取中顯示進度，讀不到時顯示無法顯示的圖示
///
/// 大小與裁切形狀由呼叫端決定
struct OrderPhotoView: View {

    // MARK: - Properties

    /// 要顯示的照片
    let reference: OrderPhotoReference

    /// 讀取並核對照片
    let loader: OrderPhotoLoader

    // MARK: - Body

    /// 依載入階段顯示進度、照片或無法顯示的圖示
    var body: some View {
        OrderPhotoContainer(reference: reference, loader: loader) { phase in
            switch phase {
            case .loading:
                placeholder {
                    ProgressView()
                }
                .accessibilityLabel("common.action.label.loading")

            case .loaded(let content):
                loadedPhoto(content)

            case .failed:
                unavailablePhoto
            }
        }
    }
}

// MARK: - Private Views

private extension OrderPhotoView {

    /// 無法顯示的照片
    var unavailablePhoto: some View {
        placeholder {
            Image(systemName: "photo")
                .foregroundStyle(LKColor.textSecondary)
        }
        .accessibilityLabel("common.ui.label.photoUnavailable")
    }

    /// 已讀出的照片；內容不是圖片時顯示無法顯示的圖示
    ///
    /// - Parameter content: 照片的內容
    /// - Returns: 照片或無法顯示的圖示
    @ViewBuilder
    func loadedPhoto(_ content: Data) -> some View {
        if let image = Image(photoData: content) {
            image
                .resizable()
                .scaledToFill()
                .accessibilityLabel("orders.edit.label.orderPhotos")
        } else {
            unavailablePhoto
        }
    }

    /// 以底色填滿範圍並置中顯示內容，朗讀成一個元素
    ///
    /// - Parameter content: 置中的內容
    /// - Returns: 沒有照片時的格子
    func placeholder(@ViewBuilder content: () -> some View) -> some View {
        Rectangle()
            .fill(LKColor.bgSubtle)
            .overlay(content: content)
            .accessibilityElement(children: .ignore)
    }
}

// MARK: - Preview

#if DEBUG

#Preview("無法顯示的照片") {
    OrderPhotoView(
        reference: OrderPhotoReference(savedPhotoHash: "sample"),
        loader: OrderPhotoLoader(photosByHash: [:])
    )
    .frame(width: 96, height: 96)
    .clipShape(LKShape.md)
}

#endif
