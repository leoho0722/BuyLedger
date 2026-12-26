//
//  PhotoLoadError.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// 訂單照片無法顯示的原因
enum PhotoLoadError: Error, Equatable, Sendable {

    /// 檔案不在或讀不出來
    case unreadable

    /// 讀得出來，但是內容和紀錄的雜湊不同
    case damaged
}
