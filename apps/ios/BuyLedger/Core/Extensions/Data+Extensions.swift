//
//  Data+Extensions.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/25.
//

import CryptoKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

// MARK: - Image Downsampling

extension Data {

    /// 將影像 data 降採樣至最長邊不超過 `maxPixelSize`，並以 JPEG 重編碼
    ///
    /// - Parameters:
    ///   - maxPixelSize: 最長邊像素上限
    ///   - compressionQuality: JPEG 壓縮品質 (0–1)
    /// - Returns: 正規化後的 JPEG data；無法解碼或編碼失敗時回傳 `nil`
    func downscaledJPEGData(maxPixelSize: CGFloat, compressionQuality: CGFloat) -> Data? {
        guard let source = CGImageSourceCreateWithData(self as CFData, nil) else {
            return nil
        }

        let thumbnailOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        guard let thumbnail = CGImageSourceCreateThumbnailAtIndex(
            source,
            0,
            thumbnailOptions as CFDictionary
        ) else {
            return nil
        }

        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            output,
            UTType.jpeg.identifier as CFString,
            1,
            nil
        ) else {
            return nil
        }

        let destinationOptions: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: compressionQuality,
        ]
        CGImageDestinationAddImage(destination, thumbnail, destinationOptions as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            return nil
        }

        return output as Data
    }
}

// MARK: - SHA-256

extension Data {

    /// 內容的 SHA-256，小寫十六進位
    var sha256: String {
        SHA256.hash(data: self).map { String(format: "%02x", $0) }.joined()
    }
}
