//
//  OrderPhotoReferenceTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `OrderPhotoReference` 的單元測試，涵蓋已存檔與暫存照片的位置與雜湊
struct OrderPhotoReferenceTests {

    /// 驗證已存檔的照片以雜湊當檔名，並記住所屬的訂單
    @Test("已存檔的照片以雜湊當檔名")
    func init_已存檔的照片_路徑就是雜湊() {
        // Given
        let hash = Data("照片".utf8).sha256

        // When
        let reference = OrderPhotoReference(savedPhotoHash: hash, orderID: "A0001")

        // Then
        #expect(reference == OrderPhotoReference(path: hash, sha256: hash, orderID: "A0001"))
    }

    /// 驗證暫存照片從檔名取得雜湊，沒有所屬的訂單
    @Test("暫存照片的雜湊來自檔名")
    func init_暫存檔_從檔名取得雜湊() {
        // Given
        let hash = Data("照片".utf8).sha256
        let stagedPath = "/photos/.staging/P1-\(hash)"

        // When
        let reference = OrderPhotoReference(stagedPhotoPath: stagedPath)

        // Then
        #expect(reference == OrderPhotoReference(path: stagedPath, sha256: hash, orderID: nil))
    }

    /// 驗證檔名格式不符時雜湊為空字串，載入時才會當成毀損，不會顯示沒有核對過的內容
    @Test("暫存檔的檔名格式不符時沒有雜湊")
    func init_檔名格式不符_雜湊為空字串() {
        // Given
        let stagedPath = "/photos/.staging/P1"

        // When
        let reference = OrderPhotoReference(stagedPhotoPath: stagedPath)

        // Then
        #expect(reference == OrderPhotoReference(path: stagedPath, sha256: "", orderID: nil))
    }
}
