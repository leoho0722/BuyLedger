//
//  BLCardRowMetrics.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/30.
//

import LeoKit
import SwiftUI

/// 卡片列的版面常數
enum BLCardRowMetrics {

    // MARK: - Properties

    /// 卡片與列左右邊緣的距離
    static let horizontalInset: CGFloat = LKSpacing.spacing16

    /// 外緣陰影所需的留白高度，需大於陰影的模糊與位移範圍
    static let edgeRoom: CGFloat = 4

    /// 內緣向列範圍外延伸的距離，使列界線處的圓角、描邊與陰影都落在裁切範圍外
    ///
    /// - Note: 連續圓角的曲線沿邊緣延伸約 1.53 倍半徑，距離小於它時，相鄰兩列的外框會在交界處內縮
    static let overflow: CGFloat = LKRadius.radius14 * 2
}
