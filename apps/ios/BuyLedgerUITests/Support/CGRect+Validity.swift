//
//  CGRect+Validity.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/11/14.
//

import CoreGraphics

// MARK: - Computed Properties

/// 提供判斷畫面框線是否可供量測、是否夠大的條件
extension CGRect {

    /// 寬與高是否都至少 44 點，先四捨五入到整數以排除座標換算的誤差
    var isMinimumHitTarget: Bool {
        isUsableFrame && width.rounded() >= 44 && height.rounded() >= 44
    }

    /// 座標與尺寸皆有限且寬高大於零時為可用框線
    var isUsableFrame: Bool {
        !isNull && !isInfinite && !isEmpty
            && origin.x.isFinite && origin.y.isFinite
            && width.isFinite && height.isFinite
            && minX.isFinite && minY.isFinite
            && maxX.isFinite && maxY.isFinite
    }
}

// MARK: - Internal Method

extension CGRect {

    /// 判斷此框線是否位於另一個框線上方
    ///
    /// - Parameter frame: 下方框線
    /// - Returns: 此框線底緣未超過下方框線頂緣時為 `true`
    func isAbove(_ frame: CGRect) -> Bool {
        maxY <= frame.minY
    }
}
