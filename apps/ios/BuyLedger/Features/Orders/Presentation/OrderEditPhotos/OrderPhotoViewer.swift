//
//  OrderPhotoViewer.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import SwiftUI

/// 載入訂單的全部照片後，以可左右滑動的檢視器顯示
struct OrderPhotoViewer: View {

    // MARK: - Properties

    /// 已讀出的照片，全部讀完之前為 `nil`；讀不到的照片為空資料，檢視器會顯示無法顯示的圖示
    @State private var photos: [Data]?

    /// 要檢視的照片，順序和訂單相同
    let references: [OrderPhotoReference]

    /// 開啟時顯示的照片位置
    let initialIndex: Int

    /// 讀取並核對照片
    let loader: OrderPhotoLoader

    // MARK: - Body

    /// 讀取中顯示進度，讀完後顯示檢視器；用 `ZStack` 包住，內容切換時才不會重新讀取
    var body: some View {
        ZStack {
            if let photos {
                BLPhotoViewer(photos: photos, initialIndex: initialIndex)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task(id: references) {
            await load()
        }
    }
}

// MARK: - Private Method

private extension OrderPhotoViewer {

    /// 依序讀出全部照片；計數與頁數要包含讀不到的照片，所以不略過它們
    func load() async {
        var loadedPhotos: [Data] = []
        for reference in references {
            do throws(PhotoLoadError) {
                loadedPhotos.append(try await loader.load(reference))
            } catch {
                loadedPhotos.append(Data())
            }
        }
        guard !Task.isCancelled else {
            return
        }
        photos = loadedPhotos
    }
}

// MARK: - Preview

#if DEBUG

#Preview("無法顯示的照片") {
    NavigationStack {
        OrderPhotoViewer(
            references: [
                OrderPhotoReference(savedPhotoHash: "first", orderID: nil),
                OrderPhotoReference(savedPhotoHash: "second", orderID: nil),
            ],
            initialIndex: 0,
            loader: .fixed()
        )
    }
}

#endif
