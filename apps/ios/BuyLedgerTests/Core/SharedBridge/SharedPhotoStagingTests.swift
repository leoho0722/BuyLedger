//
//  SharedPhotoStagingTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// `SharedPhotoStaging` 的單元測試
struct SharedPhotoStagingTests {

    /// 驗證操作執行時檔案的內容與順序正確，結束後沒有留下檔案
    ///
    /// - Throws: 讀寫暫存目錄失敗時丟出錯誤
    @Test
    func withFiles_兩筆訂單的照片_執行後刪除全部檔案() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let staging = SharedPhotoStaging(
            directory: directory.locations.rootDirectory,
            makeUUID: { UUID() }
        )
        let photosByOrder = [[Data([1]), Data([1])], [], [Data([2])]]

        // When
        let stagedPhotos = try await staging.withFiles(for: photosByOrder) {
            pathsByOrder throws(SharedLedgerError) in
            pathsByOrder.map { paths in
                paths.map { FileManager.default.contents(atPath: $0) }
            }
        }

        // Then
        #expect(stagedPhotos == photosByOrder)
        #expect(try fileNames(in: directory.locations.rootDirectory) == [])
        try directory.remove()
    }

    /// 驗證操作失敗時也刪除檔案，並丟出操作的錯誤
    ///
    /// - Throws: 讀寫暫存目錄失敗時丟出錯誤
    @Test
    func withFiles_操作失敗_刪除檔案並丟出原本的錯誤() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let staging = SharedPhotoStaging(
            directory: directory.locations.rootDirectory,
            makeUUID: { UUID() }
        )

        // When
        let error = await #expect(throws: SharedLedgerError.self) {
            try await staging.withFiles(for: [[Data([1])]]) { _ throws(SharedLedgerError) in
                throw .interrupted
            }
        }

        // Then
        #expect(error == .interrupted)
        #expect(try fileNames(in: directory.locations.rootDirectory) == [])
        try directory.remove()
    }

    /// 驗證暫存目錄不在時不自行建立，也不執行操作
    ///
    /// - Throws: 建立或刪除暫存目錄失敗時丟出錯誤
    @Test
    func withFiles_暫存目錄不在_不執行操作() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let missingDirectory = directory.locations.rootDirectory.appending(path: "missing")
        let staging = SharedPhotoStaging(directory: missingDirectory, makeUUID: { UUID() })
        let log = EventLog()

        // When
        let error = await #expect(throws: SharedLedgerError.self) {
            try await staging.withFiles(for: [[Data([1])]]) { _ throws(SharedLedgerError) in
                log.append("操作")
            }
        }

        // Then
        #expect(error == .failed(diagnosticCode: "photoStagingFailed"))
        #expect(log.events == [])
        #expect(!FileManager.default.fileExists(atPath: missingDirectory.path))
        try directory.remove()
    }
}

// MARK: - Private Method

private extension SharedPhotoStagingTests {

    /// 列出目錄內的檔案
    ///
    /// - Parameter directory: 目錄
    /// - Returns: 檔名
    /// - Throws: 讀不到目錄時丟出錯誤
    func fileNames(in directory: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: directory.path)
    }
}
