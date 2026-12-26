//
//  StagedPhotoWriterTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedData
import Foundation
import Testing
import UIKit

@testable import BuyLedger

/// `StagedPhotoWriter` 的單元測試，涵蓋正規化、檔名、部分失敗與只刪除暫存檔
@MainActor
struct StagedPhotoWriterTests {

    // spectra-scenario: order-photo-attachments / Oversized photo is downscaled
    /// 驗證照片縮到最長邊 1,600 像素並存成 JPEG，順序和選取時相同，檔名帶識別碼與內容的雜湊
    ///
    /// - Throws: 建立暫存目錄、產生影像或讀取暫存檔失敗時丟出錯誤
    @Test("照片正規化後依選取順序寫成暫存檔")
    func stage_兩張照片_正規化並依順序寫入() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let writer = makeWriter(directory: directory.locations.rootDirectory)
        let sources = [
            try makePNGData(width: 2_000, height: 1_000, color: .systemRed),
            try makePNGData(width: 300, height: 600, color: .systemBlue),
        ]

        // When
        let result = await writer.stage(sources) { $0 }

        // Then
        let contents = try result.photos.map { try Data(contentsOf: URL(filePath: $0.path)) }
        let pixelSizes = contents.map { UIImage(data: $0)?.size }
        let fileNames = result.photos.map { URL(filePath: $0.path).lastPathComponent }
        let ids = [UUID(0), UUID(1)].map(\.uuidString)
        try directory.remove()
        #expect(result.failedCount == 0)
        #expect(result.photos.map(\.id) == ids)
        #expect(fileNames == zip(ids, contents).map { "\($0)-\($1.sha256)" })
        #expect(
            pixelSizes == [
                CGSize(width: 1_600, height: 800),
                CGSize(width: 300, height: 600),
            ]
        )
        // JPEG 檔案開頭固定是這三個位元組
        #expect(contents.allSatisfy { $0.starts(with: [0xFF, 0xD8, 0xFF]) })
    }

    // spectra-scenario: order-photo-attachments / Normalization failure counts as skipped
    /// 驗證沒有內容、載入失敗與不是影像的項目各算一張失敗，其他張照樣寫入
    ///
    /// - Throws: 建立暫存目錄或產生影像失敗時丟出錯誤
    @Test("其中幾張失敗時其他張照樣寫入")
    func stage_部分項目失敗_只算失敗張數() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let writer = makeWriter(directory: directory.locations.rootDirectory)
        let image = try makePNGData(width: 40, height: 40, color: .systemRed)

        // When
        let result = await writer.stage(["照片", "沒有內容", "載入失敗", "不是影像", "照片"]) { item in
            switch item {
            case "照片":
                image

            case "不是影像":
                Data("文字".utf8)

            case "載入失敗":
                throw TestErrors.makeUnderlyingError(message: "載入失敗")

            default:
                nil
            }
        }

        // Then
        try directory.remove()
        #expect(result.photos.map(\.id) == [UUID(0), UUID(1)].map(\.uuidString))
        #expect(result.failedCount == 3)
    }

    /// 驗證暫存目錄不存在時算成失敗，不中斷匯入
    ///
    /// - Throws: 建立暫存目錄或產生影像失敗時丟出錯誤
    @Test("寫不進暫存目錄時算成失敗")
    func stage_暫存目錄不存在_算成失敗() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let writer = makeWriter(
            directory: directory.locations.rootDirectory.appending(path: "不存在")
        )
        let image = try makePNGData(width: 40, height: 40, color: .systemRed)

        // When
        let result = await writer.stage([image]) { $0 }

        // Then
        try directory.remove()
        #expect(result == PhotoImportResult(photos: [], failedCount: 1))
    }

    /// 驗證只刪除暫存目錄裡列出的檔案，上一層的已存檔照片與沒有列出的暫存檔都不動，已經不在的檔案略過
    ///
    /// - Throws: 建立暫存目錄或寫入檔案失敗時丟出錯誤
    @Test("只刪除暫存目錄裡列出的檔案")
    func discard_混入已存檔的照片_只刪除暫存檔() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let photosDirectory = directory.locations.rootDirectory
        let stagingDirectory = photosDirectory.appending(
            path: ".staging",
            directoryHint: .isDirectory
        )
        try FileManager.default.createDirectory(
            at: stagingDirectory,
            withIntermediateDirectories: true
        )
        let saved = photosDirectory.appending(path: "saved")
        let discarded = stagingDirectory.appending(path: "discarded")
        let kept = stagingDirectory.appending(path: "kept")
        for url in [saved, discarded, kept] {
            try Data("照片".utf8).write(to: url)
        }
        let missing = stagingDirectory.appending(path: "missing")
        let writer = makeWriter(directory: stagingDirectory)

        // When
        await writer.discard(paths: [missing, saved, discarded].map(\.path))

        // Then
        let remaining = [saved, discarded, kept].map {
            FileManager.default.fileExists(atPath: $0.path)
        }
        try directory.remove()
        #expect(remaining == [true, false, true])
    }

    // spectra-scenario: order-photo-attachments / Oversized photo is downscaled
    /// 驗證正式使用的規格與暫存目錄都來自共用模組
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("規格與暫存目錄來自共用模組")
    func init_共用物件_使用共用模組的規格與目錄() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let directory = environment.object.orderLedger().photoStagingDirectory

            // When
            let writer = StagedPhotoWriter(environment: environment.object, makeUUID: { UUID() })

            // Then
            #expect(writer.directory.path == directory)
            #expect(writer.maxPixelSize == 1_600)
            #expect(writer.jpegQuality == 0.75)
        }
    }
}

// MARK: - Private Method

private extension StagedPhotoWriterTests {

    /// 建立以流水號產生識別碼的寫入器
    ///
    /// - Parameter directory: 暫存目錄
    /// - Returns: 規格和正式相同的寫入器
    func makeWriter(directory: URL) -> StagedPhotoWriter {
        let identifiers = UUIDSequence()
        return StagedPhotoWriter(
            directory: directory,
            maxPixelSize: 1_600,
            jpegQuality: 0.75,
            makeUUID: { identifiers.next() }
        )
    }

    /// 繪製單一顏色的 PNG
    ///
    /// - Parameters:
    ///   - width: 寬度，單位為像素
    ///   - height: 高度，單位為像素
    ///   - color: 填滿的顏色
    /// - Returns: PNG 位元組
    /// - Throws: 無法編碼時由 `#require` 丟出
    func makePNGData(width: CGFloat, height: CGFloat, color: UIColor) throws -> Data {
        let size = CGSize(width: width, height: height)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            color.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
        return try #require(image.pngData())
    }
}
