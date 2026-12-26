//
//  BLUITestPhotoCache.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/26.
//

#if DEBUG

import Foundation
import Synchronization
import UIKit

/// UI 測試匯入照片時共用的假影像，第一次匯入時才繪製，之後重複使用同一批
final class BLUITestPhotoCache: Sendable {

    // MARK: - Properties

    /// 已繪好的假影像；`nil` 代表還沒繪過
    private let photos = Mutex<[Data]?>(nil)
}

// MARK: - Internal Method

extension BLUITestPhotoCache {

    /// 取得一張假影像，相鄰兩張的顏色不同，讓 UI 測試能區分縮圖
    ///
    /// - Parameter index: 在這次選取中的位置，超過張數時從頭重複
    /// - Returns: 單色的 JPEG
    func photo(at index: Int) -> Data {
        photos.withLock { cached in
            let photos = cached ?? drawPhotos()
            cached = photos
            return photos[index % photos.count]
        }
    }
}

// MARK: - Private Method

private extension BLUITestPhotoCache {

    /// 繪製全部的假影像
    ///
    /// - Returns: 四種顏色的 JPEG
    func drawPhotos() -> [Data] {
        let size = CGSize(width: 240, height: 240)
        let renderer = UIGraphicsImageRenderer(size: size)
        let colors: [UIColor] = [.systemBlue, .systemPink, .systemGreen, .systemOrange]
        return colors.map { color in
            renderer.jpegData(withCompressionQuality: 0.8) { context in
                color.setFill()
                context.fill(CGRect(origin: .zero, size: size))
            }
        }
    }
}

#endif
