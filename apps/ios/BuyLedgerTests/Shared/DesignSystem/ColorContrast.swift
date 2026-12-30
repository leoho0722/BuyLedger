//
//  ColorContrast.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/7/20.
//

import SwiftUI
import UIKit

@testable import BuyLedger

/// 依 WCAG 2.1 計算色彩對比比值的測試輔助工具
struct ColorContrast {

    // MARK: - Properties

    /// 解析色彩時使用的外觀情境
    let appearance: Appearance
}

// MARK: - Nested Types

extension ColorContrast {

    /// 解析動態色彩時所處的外觀與對比情境
    struct Appearance: CaseIterable, CustomStringConvertible, Sendable {

        /// 淺色外觀
        static let light = Appearance(
            userInterfaceStyle: .light,
            accessibilityContrast: .normal,
            description: "light"
        )

        /// 深色外觀
        static let dark = Appearance(
            userInterfaceStyle: .dark,
            accessibilityContrast: .normal,
            description: "dark"
        )

        /// 淺色外觀且開啟提高對比
        static let lightIncreasedContrast = Appearance(
            userInterfaceStyle: .light,
            accessibilityContrast: .high,
            description: "lightIncreasedContrast"
        )

        /// 深色外觀且開啟提高對比
        static let darkIncreasedContrast = Appearance(
            userInterfaceStyle: .dark,
            accessibilityContrast: .high,
            description: "darkIncreasedContrast"
        )

        /// 外觀與對比的四種組合
        static let allCases: [Appearance] = [
            light,
            dark,
            lightIncreasedContrast,
            darkIncreasedContrast,
        ]

        /// 淺色或深色外觀
        let userInterfaceStyle: UIUserInterfaceStyle

        /// 一般或提高對比
        let accessibilityContrast: UIAccessibilityContrast

        /// 顯示在測試結果與失敗訊息裡的情境名稱
        let description: String

        /// 對應此情境的 trait collection，供動態色彩解析使用
        var traitCollection: UITraitCollection {
            UITraitCollection(userInterfaceStyle: userInterfaceStyle)
                .replacing(UITraitAccessibilityContrast.self, value: accessibilityContrast)
        }
    }

    /// 已解析為 sRGB 分量的色彩
    struct Components: Equatable {

        /// 紅色分量
        let red: Double

        /// 綠色分量
        let green: Double

        /// 藍色分量
        let blue: Double

        /// 不透明度
        let alpha: Double
    }
}

// MARK: - Internal Method

extension ColorContrast {

    /// 回傳前景色疊在單一不透明底色之上的對比比值
    ///
    /// - Parameters:
    ///   - foreground: 前景色
    ///   - background: 背景色
    /// - Returns: 前景色與背景色之間的對比比值
    func ratio(_ foreground: Color, on background: Color) -> Double {
        ratio(foreground, on: [background])
    }

    /// 回傳前景色疊在指定圖層堆疊之上的對比比值
    ///
    /// - Parameters:
    ///   - foreground: 前景色
    ///   - layers: 由上到下排列的背景圖層
    /// - Returns: 前景色與合成背景之間的對比比值
    func ratio(_ foreground: Color, on layers: [Color]) -> Double {
        let background = composite(layers)
        let front = blend(components(of: foreground), over: background)
        return ratio(luminance(of: front), luminance(of: background))
    }

    /// 將色彩解析為此情境下的 sRGB 分量
    ///
    /// - Parameter color: 要解析的色彩
    /// - Returns: 解析後的 sRGB 分量
    func components(of color: Color) -> Components {
        let resolved = UIColor(color).resolvedColor(with: appearance.traitCollection)
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        resolved.getRed(
            &red,
            green: &green,
            blue: &blue,
            alpha: &alpha
        )
        return Components(
            red: clamp(Double(red)),
            green: clamp(Double(green)),
            blue: clamp(Double(blue)),
            alpha: clamp(Double(alpha))
        )
    }
}

// MARK: - Private Method

private extension ColorContrast {

    /// 由下而上合成圖層堆疊，回傳最終可見的底色分量
    ///
    /// - Parameter layers: 由上到下排列的背景圖層
    /// - Returns: 合成後的底色分量
    func composite(_ layers: [Color]) -> Components {
        var result: Components?
        for layer in layers.reversed() {
            let current = components(of: layer)
            if let base = result {
                result = blend(current, over: base)
            } else {
                result = current
            }
        }
        return result ?? Components(
            red: 1,
            green: 1,
            blue: 1,
            alpha: 1
        )
    }

    /// 以來源覆蓋 (source-over) 方式將前景合成到不透明底色上
    ///
    /// - Parameters:
    ///   - top: 要疊加的前景分量
    ///   - base: 不透明背景分量
    /// - Returns: 合成後的色彩分量
    func blend(_ top: Components, over base: Components) -> Components {
        Components(
            red: top.red * top.alpha + base.red * (1 - top.alpha),
            green: top.green * top.alpha + base.green * (1 - top.alpha),
            blue: top.blue * top.alpha + base.blue * (1 - top.alpha),
            alpha: 1
        )
    }

    /// 回傳分量對應的 WCAG 相對亮度
    ///
    /// - Parameter components: 要計算亮度的色彩分量
    /// - Returns: WCAG 相對亮度
    func luminance(of components: Components) -> Double {
        0.2126 * linearized(components.red)
            + 0.7152 * linearized(components.green)
            + 0.0722 * linearized(components.blue)
    }

    /// 將 sRGB 分量轉為線性光強度
    ///
    /// - Parameter channel: sRGB 色彩分量
    /// - Returns: 線性光強度
    func linearized(_ channel: Double) -> Double {
        let value = clamp(channel)
        if value <= 0.03928 {
            return value / 12.92
        }
        return pow((value + 0.055) / 1.055, 2.4)
    }

    /// 將數值限制在 0 至 1 之間，避免 extended sRGB 的超界分量污染計算
    ///
    /// - Parameter value: 要限制的數值
    /// - Returns: 限制在 0 至 1 之間的數值
    func clamp(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }

    /// 回傳兩個相對亮度之間的對比比值
    ///
    /// - Parameters:
    ///   - first: 第一個相對亮度
    ///   - second: 第二個相對亮度
    /// - Returns: 兩個相對亮度之間的對比比值
    func ratio(_ first: Double, _ second: Double) -> Double {
        (max(first, second) + 0.05) / (min(first, second) + 0.05)
    }
}
