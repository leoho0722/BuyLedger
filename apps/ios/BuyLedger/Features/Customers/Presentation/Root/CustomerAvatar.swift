//
//  CustomerAvatar.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import LeoKit
import SwiftUI

/// 客戶頁的頭像，旁邊一定有姓名，所以只作裝飾、不朗讀
struct CustomerAvatar: View {

    // MARK: - Properties

    /// 客戶姓名，取首字顯示
    let name: String

    /// 頭像的大小
    let size: LKAvatarSize

    // MARK: - Body

    /// 頭像的畫面內容
    var body: some View {
        LKAvatar(name: name, size: size, isDecorative: true)
            // 頭像的邊長固定，首字再放大會被截斷；完整的姓名就在旁邊並隨字級放大
            .dynamicTypeSize(...DynamicTypeSize.large)
    }
}

// MARK: - Preview

#Preview("客戶頭像") {
    HStack(spacing: LKSpacing.spacing12) {
        CustomerAvatar(name: "陳小美", size: .medium)
        CustomerAvatar(name: "Ariel 陳", size: .large)
    }
    .padding(LKSpacing.spacing16)
}
