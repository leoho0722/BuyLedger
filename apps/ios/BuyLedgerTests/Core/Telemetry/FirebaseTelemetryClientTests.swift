//
//  FirebaseTelemetryClientTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/27.
//

import Foundation
import Testing

@testable import BuyLedger

/// 依賴 Firebase SDK 內部位置的部分，升級 SDK 時由這裡發現改變
///
/// - Note: 測試會讀寫並刪除 SDK 的檔案，所以依序執行
@Suite(.serialized)
struct FirebaseTelemetryClientTests {

    // MARK: - Properties

    /// Firebase 留在裝置上的檔案
    private let storedFiles = FirebaseTelemetryClient.StoredFiles()

    // MARK: - Tests

    /// 驗證刪除的檔案就是 Crashlytics 保存收集開關的檔案；位置不同時，升級的裝置會在同意之前傳出舊的當機紀錄
    @Test("刪除的檔案和 Crashlytics 保存開關的檔案相同")
    func crashSettingsFileURL_目前的SDK_位置相同() throws {
        // Given
        let type = try #require(NSClassFromString("FIRCLSUserDefaults") as? NSObject.Type)

        // When
        let stored = try #require(type.init().value(forKey: "fileURL") as? URL)

        // Then
        #expect(stored.standardizedFileURL == storedFiles.crashSettingsFileURL.standardizedFileURL)
    }

    /// 驗證 Firebase 存放待傳紀錄的兩個目錄都在刪除的目錄裡；位置不同時，沒有同意也會傳出先前的紀錄
    ///
    /// - Parameter name: SDK 回傳目錄位置的方法
    @Test(
        "刪除的目錄包含 Firebase 的傳送佇列",
        arguments: ["eventDataStoragePath", "batchDataStoragePath"]
    )
    func queuedRecordsDirectoryURL_目前的SDK_包含佇列(name: String) throws {
        // Given
        let type = try #require(NSClassFromString("GDTCORFlatFileStorage") as? NSObject.Type)
        let selector = NSSelectorFromString(name)
        try #require(type.responds(to: selector))

        // When
        let queue = try #require(type.perform(selector)?.takeUnretainedValue() as? String)

        // Then
        let queueURL = URL(filePath: queue, directoryHint: .isDirectory).standardizedFileURL
        let removedURL = storedFiles.queuedRecordsDirectoryURL.standardizedFileURL
        #expect(
            queueURL.path(percentEncoded: false)
                .hasPrefix(removedURL.path(percentEncoded: false))
        )
    }

    /// 驗證正式實作真的刪除保存的開關與佇列裡的紀錄
    ///
    /// - Throws: 建立測試用的檔案失敗時丟出錯誤
    @Test("正式實作刪除保存的開關與佇列")
    func removeStoredFiles_有保存的開關與佇列_都刪除() throws {
        // Given
        let queuedRecord = storedFiles.queuedRecordsDirectoryURL
            .appending(path: "FirebaseTelemetryClientTests/record")
        let files = [storedFiles.crashSettingsFileURL, queuedRecord]
        for file in files {
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try Data("紀錄".utf8).write(to: file)
        }

        // When
        let client = FirebaseTelemetryClient()
        client.removeStoredCrashSettings()
        client.removeQueuedRecords()

        // Then
        let remaining = files.filter {
            FileManager.default.fileExists(atPath: $0.path(percentEncoded: false))
        }
        #expect(remaining == [])
    }
}
