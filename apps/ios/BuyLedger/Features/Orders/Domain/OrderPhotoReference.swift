//
//  OrderPhotoReference.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// 一張訂單照片的檔案位置與內容雜湊，內容由 `OrderPhotoLoader` 讀出
struct OrderPhotoReference: Hashable, Sendable {

    // MARK: - Properties

    /// 照片檔的路徑；相對路徑以照片目錄為準
    let path: String

    /// 內容的 SHA-256，小寫十六進位；讀出的內容不同時不顯示
    let sha256: String

    /// 照片所屬的訂單編號，讀不到時用它要求補回；還沒存檔的照片為 `nil`
    let orderID: String?
}

// MARK: - Init

extension OrderPhotoReference {

    /// 指向已存檔的照片，檔名就是內容的雜湊
    ///
    /// - Parameters:
    ///   - sha256: 內容的雜湊
    ///   - orderID: 照片所屬的訂單編號
    init(savedPhotoHash sha256: String, orderID: String?) {
        self.init(
            path: sha256,
            sha256: sha256,
            orderID: orderID
        )
    }

    /// 指向還沒存檔的暫存檔，內容的雜湊寫在檔名裡
    ///
    /// - Parameter path: 暫存檔的完整路徑；檔名不是 `StagedPhotoFileName` 的格式時雜湊為空字串，
    ///   載入時會當成內容毀損
    init(stagedPhotoPath path: String) {
        let fileName = StagedPhotoFileName(text: URL(filePath: path).lastPathComponent)
        self.init(
            path: path,
            sha256: fileName?.sha256 ?? "",
            orderID: nil
        )
    }
}
