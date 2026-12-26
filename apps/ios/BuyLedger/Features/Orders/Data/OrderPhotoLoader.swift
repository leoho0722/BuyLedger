//
//  OrderPhotoLoader.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import OSLog

/// 讀出訂單照片並核對內容，讀不到或內容不符時要求補回
struct OrderPhotoLoader: Sendable {

    // MARK: - Properties

    /// 讀出一張照片
    ///
    /// - Parameter photo: 要讀的照片
    /// - Returns: 和紀錄相同的照片內容
    /// - Throws: 檔案讀不到或內容不符時丟出 `PhotoLoadError`
    let load: Load
}

// MARK: - Nested Types

extension OrderPhotoLoader {

    /// `load` 的函式型別
    typealias Load = @Sendable (
        _ photo: OrderPhotoReference
    ) async throws(PhotoLoadError) -> Data

    /// 讀取檔案內容的函式型別
    typealias ReadFile = @Sendable (_ url: URL) throws -> Data

    /// 在背景讀檔並核對雜湊
    private struct FileReader: Sendable {

        /// 相對路徑的起點
        let photosDirectory: URL

        /// 讀取檔案的內容
        let readFile: ReadFile

        /// 讀出一張照片並核對內容，讀檔與雜湊都不佔用呼叫端的 actor
        ///
        /// - Parameter photo: 要讀的照片
        /// - Returns: 和紀錄相同的照片內容
        /// - Throws: 檔案讀不到時丟出 `.unreadable`，內容不符時丟出 `.damaged`
        @concurrent
        func read(_ photo: OrderPhotoReference) async throws(PhotoLoadError) -> Data {
            let content: Data
            do {
                content = try readFile(fileURL(of: photo))
            } catch {
                throw .unreadable
            }
            guard content.sha256 == photo.sha256 else {
                throw .damaged
            }
            return content
        }

        /// 取得照片檔的位置
        ///
        /// - Parameter photo: 要讀的照片
        /// - Returns: 照片檔的位置
        private func fileURL(of photo: OrderPhotoReference) -> URL {
            guard photo.path.hasPrefix("/") else {
                return photosDirectory.appending(path: photo.path)
            }
            return URL(filePath: photo.path)
        }
    }
}

// MARK: - Internal Method

extension OrderPhotoLoader {

    /// 建立讀取照片檔的載入器
    ///
    /// - Parameters:
    ///   - photosDirectory: 已存檔照片的目錄
    ///   - requestPhotoRepair: 讀不到或內容不符時，以訂單編號要求由另一個資料庫補回
    ///   - readFile: 讀取檔案的內容
    /// - Returns: 載入器
    static func live(
        photosDirectory: URL,
        requestPhotoRepair: @escaping LedgerMirroring.RequestPhotoRepair,
        readFile: @escaping ReadFile = { try Data(contentsOf: $0) }
    ) -> Self {
        let reader = FileReader(photosDirectory: photosDirectory, readFile: readFile)
        return Self(
            load: { photo async throws(PhotoLoadError) -> Data in
                do throws(PhotoLoadError) {
                    return try await reader.read(photo)
                } catch {
                    AppLogger.persistence.error("訂單照片無法顯示：\(String(describing: error))")
                    if let orderID = photo.orderID {
                        await requestPhotoRepair(orderID)
                    }
                    throw error
                }
            }
        )
    }

    #if DEBUG

    /// 建立不讀檔案的載入器，供 Preview 與 snapshot 使用
    ///
    /// - Parameter photosByHash: 以雜湊對應的照片內容；沒有列出的照片一律讀不到
    /// - Returns: 載入器
    static func fixed(photosByHash: [String: Data] = [:]) -> Self {
        Self(
            load: { photo async throws(PhotoLoadError) -> Data in
                guard let content = photosByHash[photo.sha256] else {
                    throw .unreadable
                }
                return content
            }
        )
    }

    #endif
}
