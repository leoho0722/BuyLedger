//
//  BLPhotoViewer.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/6/6.
//

import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// 可左右滑動切換照片的檢視器
struct BLPhotoViewer: View {

    // MARK: - Properties

    /// 是否已開啟「減少動態效果」
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 目前聚焦的照片 index，換頁時由 `TabView` 更新
    @State private var currentIndex: Int

    /// 手勢進行中的暫時位移，手勢結束後併入 ``panOffset``
    @State private var gesturePanOffset: CGSize = .zero

    /// 手勢進行中的暫時倍率，手勢結束後併入 ``zoomScale``
    @State private var gestureScale: CGFloat = 1

    /// 放大後的平移位移
    @State private var panOffset: CGSize = .zero

    /// 目前縮放倍率；大於 1 時停用換頁並改用平移
    @State private var zoomScale: CGFloat = 1

    /// 要檢視的照片集合 (依儲存順序)；無法解碼的那一頁顯示說明，仍計入張數
    private let photos: [Data]

    // MARK: - Init

    /// 建立檢視器並把初始聚焦照片設為 `initialIndex`
    ///
    /// - Parameters:
    ///   - photos: 要檢視的照片集合 (依儲存順序)
    ///   - initialIndex: 開啟時聚焦的照片 index
    init(photos: [Data], initialIndex: Int) {
        self.photos = photos
        self._currentIndex = State(initialValue: initialIndex)
    }

    // MARK: - Body

    /// 檢視器的畫面內容
    var body: some View {
        // 留邊距，避免照片延伸到 navigation bar 下方
        pager
            .padding(BLSpacing.small)
            .accessibilityIdentifier(BLAccessibilityID.PhotoViewer.root)
            .navigationTitle(Text(verbatim: counterText))
            .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Private Views

private extension BLPhotoViewer {

    /// 左右滑動的分頁影像列；每頁填滿可視範圍
    @ViewBuilder
    var pager: some View {
        // 不用 `ScrollView` 搭配 `scrollPosition`：檢視器被推進時，它不會捲到初始的第二張
        TabView(selection: $currentIndex) {
            ForEach(Array(photos.enumerated()), id: \.offset) { index, data in
                photoPage(data: data, index: index)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .tag(index)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        // 只有倍率為 1 時允許換頁
        .scrollDisabled(isZoomedIn)
        .onChange(of: currentIndex) { _, _ in
            resetZoom()
        }
    }

    /// 顯示單頁影像，無法解碼時顯示說明
    ///
    /// - Parameters:
    ///   - data: 該頁的影像 data
    ///   - index: 該頁照片的序位
    /// - Returns: 對應照片或說明的畫面內容
    @ViewBuilder
    func photoPage(data: Data, index: Int) -> some View {
        if let image = Image(photoData: data) {
            image
                .resizable()
                .scaledToFit()
                // 照片四角套小圓角；用 `mask` 而非 `clipShape`
                // 直接套在 image-backed layer 上；snapshot 光柵化時，
                // `clipShape` 在部分渲染路徑不生效，`mask` 兩者皆穩定
                .mask {
                    RoundedRectangle(cornerRadius: BLRadius.small, style: .continuous)
                }
                .scaleEffect(zoomScale * gestureScale)
                // 位移放在遮罩與縮放之後，圓角才會跟著照片一起移動
                .offset(currentPanOffset)
                .gesture(magnifyGesture)
                // 平移手勢只在放大後掛上
                // 不常駐 `simultaneousGesture`，避免未放大時攔截換頁
                .simultaneousGesture(panGesture, isEnabled: isZoomedIn)
                .onTapGesture(count: 2) {
                    toggleZoom()
                }
                .animation(Self.zoomAnimation(reduceMotion: reduceMotion), value: zoomScale)
                .accessibilityLabel("orders.edit.label.orderPhotos")
                .accessibilityIdentifier(BLAccessibilityID.PhotoViewer.image(index: index))
        } else {
            unavailablePage
        }
    }

    /// 照片無法顯示時的說明，朗讀成一個元素
    var unavailablePage: some View {
        ContentUnavailableView {
            Label("common.ui.label.photoUnavailable", systemImage: "photo")
        } description: {
            Text("common.ui.message.photoFileUnavailable")
                .foregroundStyle(.blSecondaryLabel)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Nested Types

private extension BLPhotoViewer {

    /// 照片檢視器的縮放版面常數
    enum Layout {

        /// 雙點放大時使用的倍率
        static let zoomedInScale: CGFloat = 2

        /// 手勢可達的最大縮放倍率
        static let maximumZoomScale: CGFloat = 4
    }
}

// MARK: - Internal Method

extension BLPhotoViewer {

    /// 依系統偏好決定縮放動畫
    ///
    /// - Parameter reduceMotion: 是否已開啟「減少動態效果」
    /// - Returns: 減少動態效果時為 `nil`，否則為快速動畫
    /// - Note: 此方法只依賴傳入值，不需讀取 `View` 的隔離狀態
    nonisolated static func zoomAnimation(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .snappy(duration: 0.2)
    }
}

// MARK: - Private Method

private extension BLPhotoViewer {

    /// 是否已放大
    var isZoomedIn: Bool {
        zoomScale > 1
    }

    /// 目前套用的總位移 (已提交的位移加上手勢進行中的位移)
    var currentPanOffset: CGSize {
        CGSize(
            width: panOffset.width + gesturePanOffset.width,
            height: panOffset.height + gesturePanOffset.height
        )
    }

    /// 縮放手勢：手勢中即時反映，結束時夾在 1 至 4 倍之間
    var magnifyGesture: some Gesture {
        MagnifyGesture()
            .onChanged {
                gestureScale = $0.magnification
            }
            .onEnded { value in
                gestureScale = 1
                zoomScale = min(max(zoomScale * value.magnification, 1), Layout.maximumZoomScale)
                if !isZoomedIn {
                    resetPan()
                }
            }
    }

    /// 平移手勢：僅在放大後啟用，未放大時讓換頁取得手勢
    var panGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                guard isZoomedIn else {
                    return
                }
                gesturePanOffset = value.translation
            }
            .onEnded { value in
                guard isZoomedIn else {
                    return
                }
                gesturePanOffset = .zero
                panOffset = CGSize(
                    width: panOffset.width + value.translation.width,
                    height: panOffset.height + value.translation.height
                )
            }
    }

    /// 計數文字 (目前第幾張/總張數)；navigation title 使用
    var counterText: String {
        "\(currentIndex + 1)/\(photos.count)"
    }

    /// 清除平移位移
    func resetPan() {
        panOffset = .zero
        gesturePanOffset = .zero
    }

    /// 切換一倍與兩倍的縮放
    func toggleZoom() {
        if isZoomedIn {
            resetZoom()
        } else {
            zoomScale = Layout.zoomedInScale
        }
    }

    /// 回到一倍並清除位移
    func resetZoom() {
        zoomScale = 1
        gestureScale = 1
        resetPan()
    }
}

// MARK: - Preview

#Preview("照片檢視器") {
    /// Preview 使用的純色 JPEG sample
    func sampleJPEGData(red: CGFloat, green: CGFloat, blue: CGFloat) -> Data {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let output = NSMutableData()
        guard let context = CGContext(
            data: nil,
            width: 480,
            height: 320,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ),
              let destination = CGImageDestinationCreateWithData(
                  output,
                  UTType.jpeg.identifier as CFString,
                  1,
                  nil
              ) else {
            return Data()
        }

        context.setFillColor(
            CGColor(
                red: red,
                green: green,
                blue: blue,
                alpha: 1
            )
        )
        context.fill(
            CGRect(
                x: 0,
                y: 0,
                width: 480,
                height: 320
            )
        )
        guard let image = context.makeImage() else {
            return Data()
        }

        CGImageDestinationAddImage(destination, image, nil)
        CGImageDestinationFinalize(destination)
        return output as Data
    }

    // 以 `NavigationStack` 包住模擬實際的推進呈現情境 (檢視器本身不自帶 stack)
    return NavigationStack {
        BLPhotoViewer(
            photos: [
                sampleJPEGData(red: 0.35, green: 0.6, blue: 0.9),
                sampleJPEGData(red: 0.9, green: 0.5, blue: 0.4),
                sampleJPEGData(red: 0.4, green: 0.8, blue: 0.55),
            ],
            initialIndex: 1
        )
    }
}
