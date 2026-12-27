//
//  OrderEditRoute.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// 訂單表單在同一個導覽堆疊推入的目的地；選擇器上面可以再推入新增選項頁
enum OrderEditRoute: Hashable, Sendable {

    /// 選擇器
    ///
    /// - Parameter picker: 要顯示的選擇器
    case picker(OrderEditPicker)

    /// 新增選項頁
    ///
    /// - Parameter kind: 要新增的主檔種類
    case addOption(OrderEditOptionKind)

    /// 照片檢視器
    ///
    /// - Parameter index: 開啟時顯示的照片位置
    case photoViewer(index: Int)
}
