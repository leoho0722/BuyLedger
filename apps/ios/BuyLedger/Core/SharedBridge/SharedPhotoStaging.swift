//
//  SharedPhotoStaging.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

/// 把照片寫成暫存檔交給共用模組，用完後刪除沒有被移走的檔案
struct SharedPhotoStaging: Sendable {

    // MARK: - Properties

    /// 共用模組指定的暫存目錄，由它建立
    let directory: URL

    /// 產生暫存檔的檔名
    let makeUUID: @Sendable () -> UUID
}

// MARK: - Internal Method

extension SharedPhotoStaging {

    /// 寫好全部照片後執行一次操作
    ///
    /// - Parameters:
    ///   - photosByOrder: 每筆訂單的照片
    ///   - operation: 使用暫存檔的操作，參數是每筆訂單的暫存檔路徑，順序和傳入的照片相同
    /// - Returns: 操作的結果
    /// - Throws: 照片寫不進暫存目錄時丟出 `.failed(diagnosticCode:)`，否則丟出操作本身的錯誤
    func withFiles<Value>(
        for photosByOrder: [[Data]],
        _ operation: ([[String]]) async throws(SharedLedgerError) -> Value
    ) async throws(SharedLedgerError) -> Value {
        let filesByOrder = photosByOrder.map { photos in
            photos.map { photo in
                (url: directory.appending(path: makeUUID().uuidString), photo: photo)
            }
        }
        defer {
            for file in filesByOrder.joined() {
                try? FileManager.default.removeItem(at: file.url) // 寫入成功時檔案已經被移走
            }
        }
        do {
            for file in filesByOrder.joined() {
                try file.photo.write(to: file.url)
            }
        } catch {
            throw .failed(diagnosticCode: "photoStagingFailed")
        }
        return try await operation(filesByOrder.map { files in files.map(\.url.path) })
    }
}
