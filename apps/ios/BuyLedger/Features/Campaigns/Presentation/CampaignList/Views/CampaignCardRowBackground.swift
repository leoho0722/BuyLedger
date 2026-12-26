//
//  CampaignCardRowBackground.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import LeoKit
import SwiftUI

/// 開團卡片中單一列的背景，外觀取自 `LKCard`，相鄰列之間不留界線
///
/// - Note: 卡片向列的內緣延伸後裁到列的範圍，圓角、描邊與陰影只出現在卡片外緣
struct CampaignCardRowBackground: View {

    // MARK: - Properties

    /// 列在卡片中的位置
    let position: BLCardRowPosition

    // MARK: - Body

    /// 卡片背景與列間分隔線，不攔截點擊也不進入可及性樹
    var body: some View {
        LKCard(flush: true) {
            Color.clear
        }
        .padding(.top, position.hasTopEdge ? position.topRoom : -BLCardRowMetrics.overflow)
        .padding(
            .bottom,
            position.hasBottomEdge ? position.bottomRoom : -BLCardRowMetrics.overflow
        )
        .padding(.horizontal, BLCardRowMetrics.horizontalInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // 外緣留白大於 `LKCard` 的陰影範圍，直接裁到列的範圍即可
        .clipped()
        .overlay(alignment: .bottom) {
            if position.hasDivider {
                Divider()
                    .padding(
                        .horizontal,
                        BLCardRowMetrics.horizontalInset + LKSpacing.spacing16
                    )
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
