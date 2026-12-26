//
//  StagedPhoto.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// 已正規化並寫進暫存目錄、還沒存進訂單的一張照片
struct StagedPhoto: Equatable, Identifiable, Sendable {

    // MARK: - Properties

    /// 這張照片在表單裡的識別碼
    let id: String

    /// 暫存檔的完整路徑
    let path: String
}
