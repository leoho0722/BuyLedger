//
//  OrderPhotoPhase.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// 一張訂單照片的載入階段
enum OrderPhotoPhase: Equatable, Sendable {

    /// 正在讀取
    case loading

    /// 已讀出並核對過內容
    ///
    /// - Parameter content: 照片的內容
    case loaded(Data)

    /// 讀不到或內容不符
    case failed
}
