//
//  OrderPhotoLoaderTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `OrderPhotoLoader` 的單元測試，涵蓋檔案位置、內容核對與要求補回
struct OrderPhotoLoaderTests {

    // MARK: - Properties

    /// 已存檔照片的目錄
    private let photosDirectory = URL(filePath: "/photos", directoryHint: .isDirectory)

    /// 照片的內容
    private let content = Data("照片".utf8)

    /// 記下讀了哪個檔案與要求補回的訂單
    private let log = EventLog()

    /// 驗證已存檔的照片從照片目錄讀取，暫存檔用自己的完整路徑，內容相符時不要求補回
    ///
    /// - Throws: 照片無法載入時丟出錯誤
    @Test("已存檔與暫存的照片各從自己的位置讀出")
    func load_內容相符_讀出內容且不要求補回() async throws {
        // Given
        let loader = makeLoader { _ in content }
        let stagedPath = "/photos/.staging/P1-\(content.sha256)"

        // When
        let saved = try await loader.load(
            OrderPhotoReference(savedPhotoHash: content.sha256, orderID: "A0001")
        )
        let staged = try await loader.load(OrderPhotoReference(stagedPhotoPath: stagedPath))

        // Then
        #expect(saved == content)
        #expect(staged == content)
        #expect(log.events == ["讀取 /photos/\(content.sha256)", "讀取 \(stagedPath)"])
    }

    /// 驗證檔案不在時說明讀不到，並以訂單編號要求補回一次
    @Test("檔案不在時說明讀不到並要求補回")
    func load_檔案不在_丟出讀不到並要求補回一次() async {
        // Given
        let loader = makeLoader { _ in throw CocoaError(.fileReadNoSuchFile) }

        // When / Then
        await #expect(throws: PhotoLoadError.unreadable) {
            try await loader.load(
                OrderPhotoReference(savedPhotoHash: content.sha256, orderID: "A0001")
            )
        }
        #expect(log.events == ["讀取 /photos/\(content.sha256)", "補回 A0001"])
    }

    /// 驗證檔案內容和紀錄的雜湊不同時不交出內容，並以訂單編號要求補回一次
    @Test("檔案內容和紀錄不符時不顯示並要求補回")
    func load_內容不符_丟出毀損並要求補回一次() async {
        // Given
        let loader = makeLoader { _ in Data("被改過的內容".utf8) }

        // When / Then
        await #expect(throws: PhotoLoadError.damaged) {
            try await loader.load(
                OrderPhotoReference(savedPhotoHash: content.sha256, orderID: "A0001")
            )
        }
        #expect(log.events == ["讀取 /photos/\(content.sha256)", "補回 A0001"])
    }

    /// 驗證還沒存檔的照片沒有訂單可以補回，只說明原因
    @Test("還沒存檔的照片讀不到時不要求補回")
    func load_暫存檔不在_只丟出讀不到() async {
        // Given
        let loader = makeLoader { _ in throw CocoaError(.fileReadNoSuchFile) }
        let stagedPath = "/photos/.staging/P1-\(content.sha256)"

        // When / Then
        await #expect(throws: PhotoLoadError.unreadable) {
            try await loader.load(OrderPhotoReference(stagedPhotoPath: stagedPath))
        }
        #expect(log.events == ["讀取 \(stagedPath)"])
    }

    /// 驗證預設的讀檔方式讀出磁碟上的檔案
    ///
    /// - Throws: 建立暫存目錄、寫入檔案或載入照片失敗時丟出錯誤
    @Test("預設從磁碟讀出照片")
    func load_磁碟上的照片_讀出內容() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let photosDirectory = directory.locations.rootDirectory
        try content.write(to: photosDirectory.appending(path: content.sha256))
        let loader = OrderPhotoLoader.live(
            photosDirectory: photosDirectory,
            requestPhotoRepair: { [log] orderID in log.append("補回 \(orderID)") }
        )

        // When
        let loaded = try await loader.load(
            OrderPhotoReference(savedPhotoHash: content.sha256, orderID: "A0001")
        )

        // Then
        try directory.remove()
        #expect(loaded == content)
        #expect(log.events.isEmpty)
    }

    /// 驗證固定資料的載入器只交出列出的照片
    ///
    /// - Throws: 列出的照片無法載入時丟出錯誤
    @Test("固定資料的載入器沒有列出的照片讀不到")
    func fixed_沒有列出的照片_丟出讀不到() async throws {
        // Given
        let loader = OrderPhotoLoader.fixed(photosByHash: [content.sha256: content])

        // When
        let listed = try await loader.load(
            OrderPhotoReference(savedPhotoHash: content.sha256, orderID: "A0001")
        )

        // Then
        #expect(listed == content)
        await #expect(throws: PhotoLoadError.unreadable) {
            try await loader.load(OrderPhotoReference(savedPhotoHash: "沒有列出", orderID: "A0001"))
        }
    }
}

// MARK: - Private Method

private extension OrderPhotoLoaderTests {

    /// 建立會記下讀取與補回的載入器
    ///
    /// - Parameter readFile: 讀取檔案的替身
    /// - Returns: 載入器
    func makeLoader(readFile: @escaping OrderPhotoLoader.ReadFile) -> OrderPhotoLoader {
        .live(
            photosDirectory: photosDirectory,
            requestPhotoRepair: { [log] orderID in log.append("補回 \(orderID)") },
            readFile: { [log] url in
                log.append("讀取 \(url.path)")
                return try readFile(url)
            }
        )
    }
}
