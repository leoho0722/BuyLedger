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
enum SnapshotAppearance: Sendable {

    /// 深色外觀，字級不變
    case dark

    /// 支援範圍內最大的字級 (AX3)，淺色外觀
    case largestText

    /// 系統最大的字級 (AX5)，淺色外觀
    case accessibility5Text

    /// 淺色外觀，字級不變
    case light

    // MARK: - Properties

    /// 深色外觀與最大字級兩種組合
    static let darkAndLargestText: [Self] = [.dark, .largestText]
}

// MARK: - Computed Properties

extension SnapshotAppearance {

    /// 快照檔名使用的名稱
    ///
    /// - Note: `accessibility5Text` 沿用 `largestText` 的名稱，基準圖的檔名才不會改；兩者不可用在同一個測試
    var name: String {
        switch self {
        case .dark:
            "dark"

        case .largestText, .accessibility5Text:
            "largestText"

        case .light:
            "light"
        }
    }

    /// 顏色的外觀
    var colorScheme: ColorScheme {
        switch self {
        case .dark:
            .dark

        case .largestText, .accessibility5Text, .light:
            .light
        }
    }

    /// 文字大小
    var dynamicTypeSize: DynamicTypeSize {
        switch self {
        case .dark, .light:
            .large

        case .largestText:
            .accessibility3

        case .accessibility5Text:
            .accessibility5
        }
    }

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
