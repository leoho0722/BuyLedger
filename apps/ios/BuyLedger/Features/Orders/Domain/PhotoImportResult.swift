//
//  PhotoImportResult.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/19.
//

import Foundation

/// 照片匯入成功的暫存檔與失敗張數
struct PhotoImportResult: Equatable, Sendable {

    // MARK: - Properties

    /// 正規化並寫進暫存目錄的照片，順序和選取時相同
    let photos: [StagedPhoto]

    /// 載入、正規化或寫入失敗的照片張數
    let failedCount: Int
}
