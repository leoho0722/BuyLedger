//
//  OrderPhotoViewerTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import SwiftUI
import Testing
import UIKit

@testable import BuyLedger

/// `OrderPhotoViewer` 的單元測試，涵蓋從表單推進之後顯示的照片
struct OrderPhotoViewerTests {

    // spectra-scenario: order-photo-attachments / Tapping a thumbnail opens the viewer at that photo
    /// 驗證從任何一張縮圖推進時，畫面上就是那一張照片，不只是計數正確
    ///
    /// - Parameter initialIndex: 開啟時要顯示的照片位置
    /// - Throws: 沒有可用的視窗場景、照片沒有推進或畫出來，或等待被取消時丟出錯誤
    @Test(arguments: 0..<3)
    @MainActor
    func body_推進到指定的照片_畫面顯示那一張(initialIndex: Int) async throws {
        // Given
        let colors: [UIColor] = [.red, .green, .blue]
        let hashes = colors.indices.map { "photo-\($0)" }
        let photosByHash = Dictionary(
            uniqueKeysWithValues: zip(hashes, colors.map(makePhoto(color:)))
        )
        let navigation = PhotoNavigation()
        let window = try await ViewLayoutMeasurementSupport.show(
            PhotoNavigationHost(
                navigation: navigation,
                references: hashes.map(OrderPhotoReference.init(savedPhotoHash:)),
                loader: .fixed(photosByHash: photosByHash)
            )
        )
        defer {
            window.isHidden = true
            window.rootViewController = nil
        }

        // When
        navigation.route = [initialIndex]
        try await waitForPush(in: window)
        let dominantChannel = try await waitForDominantChannel(atCenterOf: window)

        // Then
        #expect(dominantChannel == initialIndex)
    }
}

// MARK: - Nested Types

private extension OrderPhotoViewerTests {

    /// 測試用的導覽路徑，視窗顯示之後才推進
    @MainActor
    @Observable
    final class PhotoNavigation {

        /// 已推進的照片位置
        var route: [Int] = []
    }

    /// 和編輯表單相同，以 `NavigationStack` 推進照片檢視
    struct PhotoNavigationHost: View {

        /// 導覽路徑
        @Bindable var navigation: PhotoNavigation

        /// 要檢視的照片
        let references: [OrderPhotoReference]

        /// 讀取照片
        let loader: OrderPhotoLoader

        /// 空白的根畫面，推進後才是照片檢視
        var body: some View {
            NavigationStack(path: $navigation.route) {
                Color.clear
                    .navigationDestination(for: Int.self) { index in
                        OrderPhotoViewer(
                            references: references,
                            initialIndex: index,
                            loader: loader
                        )
                    }
            }
        }
    }
}

// MARK: - Private Method

private extension OrderPhotoViewerTests {

    /// 等推進的動畫結束
    ///
    /// - Parameter window: 顯示中的視窗
    /// - Throws: 五秒內沒有推進完成時 `#require` 丟出錯誤；等待被取消時丟出 `CancellationError`
    @MainActor
    func waitForPush(in window: UIWindow) async throws {
        for _ in 0..<50 {
            try await ContinuousClock().sleep(for: .milliseconds(100))
            let navigation = ViewLayoutMeasurementSupport.navigationController(in: window)
            if let navigation,
                navigation.viewControllers.count == 2,
                navigation.transitionCoordinator == nil {
                return
            }
        }
        try #require(Bool(false), "照片檢視沒有推進完成")
    }

    /// 等照片畫出來而且不再變動，再讀正中央的顏色
    ///
    /// - Parameter window: 推進已經結束的視窗
    /// - Returns: 紅、綠、藍依序為 0、1、2
    /// - Throws: 檢查 50 次後仍沒有穩定的照片時 `#require` 丟出錯誤；等待被取消時丟出 `CancellationError`
    @MainActor
    func waitForDominantChannel(atCenterOf window: UIWindow) async throws -> Int {
        var recent: [Int?] = []
        for _ in 0..<50 {
            try await ContinuousClock().sleep(for: .milliseconds(100))
            recent.append(try dominantChannel(atCenterOf: window))
            // 連續五次相同才算穩定，捲動位置可能在推進之後才修正
            let latest = recent.suffix(5).compactMap { $0 }
            if latest.count == 5, Set(latest).count == 1 {
                return latest[0]
            }
        }
        return try #require(nil as Int?, "照片沒有穩定下來，最後讀到 \(recent.suffix(5))")
    }

    /// 畫出單色的照片
    ///
    /// - Parameter color: 照片的顏色
    /// - Returns: PNG 資料
    @MainActor
    func makePhoto(color: UIColor) -> Data {
        let size = CGSize(width: 120, height: 120)
        return UIGraphicsImageRenderer(size: size).pngData { context in
            color.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
    }

    /// 找出視窗正中央明顯最亮的色版，用來分辨畫面上是哪一張照片
    ///
    /// - Parameter window: 顯示中的視窗
    /// - Returns: 紅、綠、藍依序為 0、1、2；還畫不出內容，或三個色版差不多亮時為 `nil`
    /// - Throws: 讀不到像素時 `#require` 丟出錯誤
    @MainActor
    func dominantChannel(atCenterOf window: UIWindow) throws -> Int? {
        let center = CGPoint(x: window.bounds.midX, y: window.bounds.midY)
        let area = CGRect(origin: center, size: CGSize(width: 1, height: 1))
        var isDrawn = false
        let image = UIGraphicsImageRenderer(bounds: area).image { _ in
            isDrawn = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        guard isDrawn else {
            return nil
        }
        let context = try #require(
            CGContext(
                data: nil,
                width: 1,
                height: 1,
                bitsPerComponent: 8,
                bytesPerRow: 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        )
        context.draw(try #require(image.cgImage), in: CGRect(x: 0, y: 0, width: 1, height: 1))
        let bytes = try #require(context.data).assumingMemoryBound(to: UInt8.self)
        let channels = [Int(bytes[0]), Int(bytes[1]), Int(bytes[2])]
        let descendingIndices = channels.indices.sorted { channels[$0] > channels[$1] }
        let difference = channels[descendingIndices[0]] - channels[descendingIndices[1]]
        return difference > 100 ? descendingIndices[0] : nil
    }
}
