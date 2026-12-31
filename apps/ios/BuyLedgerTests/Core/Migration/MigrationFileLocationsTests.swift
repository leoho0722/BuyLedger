//
//  MigrationFileLocationsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation
import Testing

@testable import BuyLedger

/// `MigrationFileLocations` 的單元測試
struct MigrationFileLocationsTests {

    /// 驗證正式執行的位置；已經發出的版本會在這些位置留下檔案，改動後新版本會找不到
    @Test
    func init_ApplicationSupport目錄_各檔案在固定的位置() {
        // Given
        let locations = MigrationFileLocations(rootDirectory: .applicationSupportDirectory)
        let root = URL.applicationSupportDirectory.path

        // When
        let paths = [
            locations.legacyStoreURL,
            locations.sharedDatabaseDirectory,
            locations.photosDirectory,
            locations.backupsDirectory,
        ].map(\.path)

        // Then
        #expect(
            paths == [
                "\(root)/BuyLedger.store",
                "\(root)/BuyLedger-shared",
                "\(root)/BuyLedger-shared/OrderPhotos",
                "\(root)/MigrationBackups",
            ]
        )
    }

    /// 驗證讀不到根目錄時分得出來，不當成沒有移開過
    @Test
    func movedAsideDirectoryNames_根目錄不存在_回傳沒有結果() {
        // Given
        let locations = MigrationFileLocations(
            rootDirectory: URL.temporaryDirectory.appending(path: UUID().uuidString)
        )

        // When
        let names = locations.movedAsideDirectoryNames()

        // Then
        #expect(names == nil)
    }
}
