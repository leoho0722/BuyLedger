//
//  StagedPhotoWriter.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedCapabilities
import BuyLedgerSharedData
import Foundation
import OSLog

/// 把選取的照片正規化後寫進共用模組指定的暫存目錄，存檔時由共用模組移走
struct StagedPhotoWriter: Sendable {

    // MARK: - Properties

    /// 共用模組指定的暫存目錄，由它建立
    let directory: URL

    /// 照片最長邊的像素上限
    let maxPixelSize: CGFloat

    /// JPEG 的壓縮品質 (0–1)
    let jpegQuality: CGFloat

    /// 產生照片的識別碼
    let makeUUID: @Sendable () -> UUID
}

// MARK: - Init

extension StagedPhotoWriter {

    /// 依共用模組的規格與暫存目錄建立
    ///
    /// - Parameters:
    ///   - environment: 共用模組的組裝結果
    ///   - makeUUID: 產生照片的識別碼
    init(environment: SharedEnvironment, makeUUID: @escaping @Sendable () -> UUID) {
        let spec = environment.photoNormalizationSpec()
        self.init(
            directory: URL(
                filePath: environment.orderLedger().photoStagingDirectory,
                directoryHint: .isDirectory
            ),
            maxPixelSize: CGFloat(spec.maxPixelSize),
            jpegQuality: CGFloat(spec.jpegQuality),
            makeUUID: makeUUID
        )
    }
}

// MARK: - Internal Method

extension StagedPhotoWriter {

    /// 依序載入、正規化並寫成暫存檔，其中一張失敗不影響其他張
    ///
    /// - Parameters:
    ///   - items: 使用者選取的項目
    ///   - load: 取得一個項目的原始內容，沒有內容時為 `nil`
    /// - Returns: 寫好的暫存檔與失敗張數
    func stage<Item: Sendable>(
        _ items: [Item],
        load: @Sendable (Item) async throws -> Data?
    ) async -> PhotoImportResult {
        var photos: [StagedPhoto] = []
        var failedCount = 0
        for item in items {
            do {
                guard let raw = try await load(item), let photo = try await write(raw) else {
                    failedCount += 1
                    continue
                }
                photos.append(photo)
            } catch {
                AppLogger.persistence.error("照片匯入失敗：\(String(describing: error))")
                failedCount += 1
            }
        }
        return PhotoImportResult(photos: photos, failedCount: failedCount)
    }

    /// 刪除不會存檔的暫存檔；不在暫存目錄裡的路徑不處理
    ///
    /// - Parameter paths: 暫存檔的完整路徑
    @concurrent
    func discard(paths: [String]) async {
        for path in paths {
            let url = URL(filePath: path)
            // 只刪自己寫的暫存檔，已存檔的照片不可以被這裡刪掉
            guard url.deletingLastPathComponent().path == directory.path else {
                AppLogger.persistence.error("要刪除的照片不在暫存目錄")
                continue
            }
            try? FileManager.default.removeItem(at: url) // 已經不在就是要的結果，其餘由共用模組定期清理
        }
    }
}

// MARK: - Private Method

private extension StagedPhotoWriter {

    /// 正規化一張照片並寫成暫存檔，不佔用呼叫端的 actor
    ///
    /// - Parameter raw: 照片的原始內容
    /// - Returns: 寫好的暫存檔；內容無法解碼時為 `nil`
    /// - Throws: 寫不進暫存目錄時丟出檔案系統的錯誤
    @concurrent
    func write(_ raw: Data) async throws -> StagedPhoto? {
        guard let content = raw.downscaledJPEGData(
            maxPixelSize: maxPixelSize,
            compressionQuality: jpegQuality
        ) else {
            return nil
        }
        let fileName = StagedPhotoFileName(id: makeUUID().uuidString, sha256: content.sha256)
        let url = directory.appending(path: fileName.text)
        try content.write(to: url, options: .atomic)
        return StagedPhoto(id: fileName.id, path: url.path)
    }
}
