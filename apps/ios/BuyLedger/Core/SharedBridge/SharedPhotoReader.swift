//
//  SharedPhotoReader.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedData
import Foundation
import OSLog

/// 讀取共用資料庫的照片檔，並確認內容和紀錄相同
struct SharedPhotoReader: Sendable {

    // MARK: - Properties

    /// 讀取檔案的內容
    var readFile: @Sendable (URL) throws -> Data = { try Data(contentsOf: $0) }
}

// MARK: - Internal Method

extension SharedPhotoReader {

    /// 讀出一筆訂單的全部照片
    ///
    /// - Parameter files: 共用模組交出的照片檔
    /// - Returns: 照片的內容，順序不變；有任何一個檔案不在、讀不出來或內容和紀錄不同時為 `nil`
    func readPhotos(_ files: [SharedData.photo.PhotoFile]) -> [Data]? {
        do {
            return try files.map { file in
                let content = try readFile(URL(filePath: file.path))
                // 毀損的內容不可以交出去，存檔後會蓋掉 SwiftData 完好的那一份
                guard content.sha256 == file.sha256 else {
                    throw SharedLedgerError.failed(diagnosticCode: "photoFileDamaged")
                }
                return content
            }
        } catch {
            AppLogger.persistence.error("照片檔讀不出來：\(String(describing: error))")
            return nil
        }
    }
}
