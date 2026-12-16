//
//  BLDonutSegment.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/4/30.
//

import SwiftUI

/// 圈狀圖使用的單一區段
struct BLDonutSegment: Identifiable {

    // MARK: - Properties

    /// 區段的識別值，由呼叫端給定且在同一張圖內不重複；區段名稱相同時靠它區分，不與顯示文字混用
    let id: String

    /// 區段名稱，只用於圖例與朗讀
    let label: String

    /// 區段數值
    let value: Double

    /// 區段色彩
    let color: Color

    /// 供輔助技術朗讀的數值描述
    let valueDescription: String
}
