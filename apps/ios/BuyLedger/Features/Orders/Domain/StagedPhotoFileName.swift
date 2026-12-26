//
//  StagedPhotoFileName.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// 照片暫存檔的檔名，由識別碼與內容的雜湊組成
///
/// 共用的表單只記住暫存檔的路徑，把雜湊寫進檔名，顯示前才能核對內容
struct StagedPhotoFileName: Equatable, Sendable {

    // MARK: - Properties

    /// 這張照片在表單裡的識別碼
    let id: String

    /// 內容的 SHA-256，小寫十六進位
    let sha256: String
}

// MARK: - Init

extension StagedPhotoFileName {

    /// 從檔名還原識別碼與雜湊
    ///
    /// - Parameter text: 暫存檔的檔名；格式不符時建立失敗
    init?(text: String) {
        guard let match = text.wholeMatch(of: /(.+)-([0-9a-f]{64})/) else {
            return nil
        }
        self.init(id: String(match.1), sha256: String(match.2))
    }
}

// MARK: - Computed Properties

extension StagedPhotoFileName {

    /// 寫進檔案系統的檔名
    var text: String {
        "\(id)-\(sha256)"
    }
}
