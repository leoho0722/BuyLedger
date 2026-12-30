//
//  SnapshotAppearance.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/30.
//

import SwiftUI
import Testing
import UIKit

/// 快照要驗證的外觀與字級組合
struct SnapshotAppearance: Sendable {

    // MARK: - Properties

    /// 深色外觀，字級不變
    static let dark = SnapshotAppearance(name: "dark", colorScheme: .dark, dynamicTypeSize: .large)

    /// 支援範圍內最大的字級 (AX3)，淺色外觀
    static let largestText = SnapshotAppearance(
        name: "largestText",
        colorScheme: .light,
        dynamicTypeSize: .accessibility3
    )

    /// 淺色外觀，字級不變
    static let light = SnapshotAppearance(
        name: "light",
        colorScheme: .light,
        dynamicTypeSize: .large
    )

    /// 深色外觀與最大字級兩種組合
    static let darkAndLargestText = [dark, largestText]

    /// 快照檔名使用的名稱
    let name: String

    /// 顏色的外觀
    let colorScheme: ColorScheme

    /// 文字大小
    let dynamicTypeSize: DynamicTypeSize
}

// MARK: - Computed Properties

extension SnapshotAppearance {

    /// 解析動態色彩時使用的外觀
    var interfaceStyle: UIUserInterfaceStyle {
        colorScheme == .dark ? .dark : .light
    }

    /// 是否使用輔助使用的大字級
    var isLargestText: Bool {
        dynamicTypeSize.isAccessibilitySize
    }
}

// MARK: - Internal Method

extension SnapshotAppearance {

    /// 取得看得到整個畫面內容的高度
    ///
    /// - Parameters:
    ///   - regular: 一般字級的高度
    ///   - largest: 最大字級的高度
    /// - Returns: 這個字級使用的高度
    func height(regular: CGFloat, largest: CGFloat) -> CGFloat {
        isLargestText ? largest : regular
    }
}

// MARK: - CustomTestStringConvertible

extension SnapshotAppearance: CustomTestStringConvertible {

    /// 顯示在測試結果裡的組合名稱
    var testDescription: String {
        name
    }
}
