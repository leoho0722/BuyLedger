//
//  BLReadableScrollMargins.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/31.
//

import SwiftUI

/// 捲動容器超過閱讀寬度上限時的內容邊距；沒有超過時沿用系統預設
struct BLReadableScrollMargins {

    // MARK: - Properties

    /// 捲動容器的可用寬度
    let containerWidth: CGFloat

    /// 已依字級縮放的內容上限寬度
    let maximumWidth: CGFloat
}

// MARK: - Computed Properties

extension BLReadableScrollMargins {

    /// 兩側各自的水平邊距，是超出上限部分的一半；容器寬度不超過上限時為 `nil`
    var horizontal: CGFloat? {
        guard containerWidth > maximumWidth else {
            return nil
        }
        return (containerWidth - maximumWidth) / 2
    }
}

// MARK: - Internal Method

extension BLReadableScrollMargins {

    /// 計算 List 與 Form 需套用的左右安全區與閱讀邊距
    ///
    /// - Parameter safeAreaInsets: 容器的安全區
    /// - Returns: 左右邊距；容器寬度不超過上限時兩者皆為 `nil`
    func edges(including safeAreaInsets: EdgeInsets) -> (leading: CGFloat?, trailing: CGFloat?) {
        guard let horizontal else {
            return (nil, nil)
        }
        return (safeAreaInsets.leading + horizontal, safeAreaInsets.trailing + horizontal)
    }
}
