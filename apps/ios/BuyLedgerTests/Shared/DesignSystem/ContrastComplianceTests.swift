//
//  ContrastComplianceTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/7/20.
//

import LeoKit
import SwiftUI
import Testing

@testable import BuyLedger

/// `ColorContrast` 的單元測試，涵蓋設計系統文字與底色在四種外觀下的對比下限
struct ContrastComplianceTests {

    // spectra-scenario: design-system-color-contrast / Initials are legible in every appearance
    // spectra-scenario: design-system-color-contrast / Increased contrast is honored
    /// 驗證已套 LeoKit 的畫面用到的文字與底色組合，每個外觀情境都達到文字對比下限
    ///
    /// LeoKit 的顏色沒有高對比的色值，開啟提高對比時以一般色值達到下限
    ///
    /// - Parameter appearance: 要驗證的外觀情境
    @Test(arguments: ColorContrast.Appearance.allCases)
    func text_LeoKit文字疊在底色_對比達文字下限(appearance: ColorContrast.Appearance) {
        // Given
        // 承載資訊的文字對比下限
        let textFloor = 4.5
        let combinations: [(name: String, text: Color, backgrounds: [Color])] = [
            (
                "主要文字",
                LKColor.textPrimary,
                [LKColor.bgSurface, LKColor.bgCanvas, LKColor.bgSubtle, .blSurface]
            ),
            (
                "次要文字",
                LKColor.textSecondary,
                [
                    LKColor.bgSurface,
                    LKColor.bgCanvas,
                    LKColor.bgSubtle,
                    .blBackground,
                    .blSurface,
                ]
            ),
            (
                "品牌色文字",
                LKColor.brandInk,
                [LKColor.bgSurface, LKColor.bgCanvas, LKColor.brandSubtle, .blSurface]
            ),
            ("品牌色按鈕", LKColor.brand, [LKColor.bgSurface, LKColor.bgCanvas, LKColor.warningSubtle]),
            ("連結", LKColor.textLink, [LKColor.bgSurface, LKColor.bgCanvas, .blSurface]),
            ("品牌底色上的文字", LKColor.textOnBrand, [LKColor.brand]),
            ("成功或上升", LKColor.successInk, [LKColor.bgSurface, LKColor.successSubtle, .blSurface]),
            ("錯誤或下降", LKColor.dangerInk, [LKColor.bgSurface, .blSurface]),
            ("警告", LKColor.warningInk, [LKColor.warningSubtle]),
            ("短暫提示", LKColor.textOnInverse, [LKColor.bgInverse]),
        ]
        let contrast = ColorContrast(appearance: appearance)

        for combination in combinations {
            for background in combination.backgrounds {
                // When
                let ratio = contrast.ratio(combination.text, on: background)

                // Then
                #expect(
                    ratio >= textFloor,
                    "\(combination.name)疊在 \(background) 上，在 \(appearance) 下僅 \(ratio)"
                )
            }
        }
    }

    /// 驗證已套 LeoKit 的畫面單獨表達意義的圖形，每個外觀情境都達到圖形對比下限
    ///
    /// - Parameter appearance: 要驗證的外觀情境
    @Test(arguments: ColorContrast.Appearance.allCases)
    func graphic_LeoKit圖形疊在底色_對比達圖形下限(appearance: ColorContrast.Appearance) {
        // Given
        let deleteIcon = LKColor.danger
        let buttonBorder = LKColor.borderControl
        let contrast = ColorContrast(appearance: appearance)

        // When
        let deleteRatio = contrast.ratio(deleteIcon, on: LKColor.bgSurface)
        let borderRatio = contrast.ratio(buttonBorder, on: LKColor.bgCanvas)

        // Then
        #expect(deleteRatio >= 3, "刪除圖示在 \(appearance) 下僅 \(deleteRatio)")
        #expect(borderRatio >= 3, "按鈕外框在 \(appearance) 下僅 \(borderRatio)")
    }

    // spectra-scenario: design-system-color-contrast / Badge text is legible in every tone
    // spectra-scenario: design-system-color-contrast / Badge text is legible in every tone / badge tones over the card surface
    // spectra-scenario: design-system-color-contrast / Increased contrast is honored
    /// 驗證標記的文字疊在標記底色與卡片上，每種色調與外觀情境都達到文字對比下限
    ///
    /// 圓點和文字同一個顏色，所以也達到圖形的下限；深色外觀的底色是半透明的，要連同卡片一起合成
    ///
    /// - Parameters:
    ///   - tone: 要驗證的標記色調
    ///   - appearance: 要驗證的外觀情境
    @Test(arguments: LKBadgeTone.allCases, ColorContrast.Appearance.allCases)
    func badgeTone_標記文字疊在標記底色_對比達文字下限(tone: LKBadgeTone, appearance: ColorContrast.Appearance) {
        // Given
        // 承載資訊的文字對比下限
        let textFloor = 4.5
        let colors = badgeColors(for: tone)
        let contrast = ColorContrast(appearance: appearance)

        // When
        let ratio = contrast.ratio(
            colors.text,
            on: [colors.background, LKColor.bgSurface]
        )

        // Then
        #expect(ratio >= textFloor, "\(tone) 標記的文字在 \(appearance) 下僅 \(ratio)")
    }

    // spectra-scenario: design-system-color-contrast / Customer rank badge is legible at every rank
    /// 驗證前三名的名次疊在標記底色與卡片上，每個名次與外觀情境都達到文字對比下限
    ///
    /// - Parameters:
    ///   - rank: 要驗證的名次
    ///   - appearance: 要驗證的外觀情境
    @Test(arguments: [1, 2, 3], ColorContrast.Appearance.allCases)
    @MainActor
    func rankTone_名次疊在標記底色_對比達文字下限(rank: Int, appearance: ColorContrast.Appearance) {
        // Given
        // 承載資訊的文字對比下限
        let textFloor = 4.5
        let card = CustomerTopCard(
            customer: CustomerSummary(
                name: "陳小美",
                tier: .vip,
                orderCount: 12,
                totalSpent: 48_600,
                lastOrderDate: Date(timeIntervalSince1970: 1_777_000_000)
            ),
            rank: rank
        )
        let colors = badgeColors(for: card.badgeTone)
        let contrast = ColorContrast(appearance: appearance)

        // When
        let ratio = contrast.ratio(
            colors.text,
            on: [colors.background, LKColor.bgSurface]
        )

        // Then
        #expect(ratio >= textFloor, "第 \(rank) 名在 \(appearance) 下僅 \(ratio)")
    }

    /// 驗證熱力圖各級的數字疊在該級底色上，每級與外觀情境都達到文字對比下限
    ///
    /// - Parameters:
    ///   - depth: 要驗證的熱力圖級數
    ///   - appearance: 要驗證的外觀情境
    @Test(arguments: BLHeatmapDepth.allCases, ColorContrast.Appearance.allCases)
    func numeral_熱力圖數字疊在底色_對比達文字下限(depth: BLHeatmapDepth, appearance: ColorContrast.Appearance) {
        // Given
        // 承載資訊的文字對比下限
        let textFloor = 4.5
        let numeral = depth.numeral
        let background = depth.background
        let contrast = ColorContrast(appearance: appearance)

        // When
        let ratio = contrast.ratio(numeral, on: background)

        // Then
        #expect(ratio >= textFloor, "熱力圖第 \(depth.rawValue) 級數字在 \(appearance) 下僅 \(ratio)")
    }

    /// 驗證熱力圖相鄰兩級的底色對比至少為 1.2，肉眼可分辨深淺
    ///
    /// - Parameter appearance: 要驗證的外觀情境
    @Test(arguments: ColorContrast.Appearance.allCases)
    func background_相鄰熱力圖級數_底色可目視區分(appearance: ColorContrast.Appearance) {
        // Given
        let levels = BLHeatmapDepth.allCases
        let contrast = ColorContrast(appearance: appearance)

        // When
        let ratios = zip(levels, levels.dropFirst()).map { lower, upper in
            contrast.ratio(lower.background, on: upper.background)
        }

        // Then
        for (index, ratio) in ratios.enumerated() {
            #expect(
                ratio >= 1.2,
                "熱力圖第 \(levels[index].rawValue) 與第 \(levels[index + 1].rawValue) 級底色在 \(appearance) 下僅差 \(ratio)"
            )
        }
    }

    /// 驗證彩底主卡的白字疊在漸層兩端時，每種外觀情境都達到文字對比下限
    ///
    /// - Parameter appearance: 要驗證的外觀情境
    @Test(arguments: ColorContrast.Appearance.allCases)
    func gradientColors_彩底主卡漸層兩端_白字達文字對比下限(appearance: ColorContrast.Appearance) {
        // Given
        // 承載資訊的文字對比下限
        let textFloor = 4.5
        let ends = BLHeroCardBackground().gradientColors
        let contrast = ColorContrast(appearance: appearance)

        // When
        let ratios = ends.map {
            contrast.ratio(.white, on: $0)
        }

        // Then
        for ratio in ratios {
            #expect(ratio >= textFloor, "主卡白字在 \(appearance) 下對漸層端僅 \(ratio)")
        }
    }

    // spectra-scenario: design-system-color-contrast / Every named color resolves to its resource
    /// 驗證每個具名色彩資源都解析到資源，而非靜默回退成系統預設色
    ///
    /// - Parameter appearance: 要驗證的外觀情境
    @Test(arguments: ColorContrast.Appearance.allCases)
    func components_所有具名色彩資源_皆解析到資源而非系統預設色(appearance: ColorContrast.Appearance) {
        // Given
        let contrast = ColorContrast(appearance: appearance)
        let fallback = contrast.components(
            of: Color("BLResourceThatDoesNotExist", bundle: .assets)
        )
        var resources: [(name: String, color: Color)] = [
            ("BLHeroGradientStart", BLHeroCardBackground().gradientColors[0]),
            ("BLHeroGradientEnd", BLHeroCardBackground().gradientColors[1]),
        ]
        for depth in BLHeatmapDepth.allCases {
            resources.append(("熱力圖第 \(depth.rawValue) 級底色", depth.background))
            resources.append(("熱力圖第 \(depth.rawValue) 級數字", depth.numeral))
        }

        // When
        let resolved = resources.map {
            ($0.name, contrast.components(of: $0.color))
        }

        // Then
        for (name, components) in resolved {
            #expect(components != fallback, "\(name) 在 \(appearance) 下回退為系統預設色，代表具名資源沒有解析到")
        }
    }

    // spectra-scenario: design-system-color-contrast / Form and list footers are held to the floor
    /// 驗證改走次要標籤色的圖表軸標籤與區段標題，疊在卡片與畫面背景上都達到文字對比下限
    ///
    /// - Parameter appearance: 要驗證的外觀情境
    @Test(arguments: ColorContrast.Appearance.allCases)
    func blSecondaryLabel_疊在卡片與畫面背景_對比達文字下限(appearance: ColorContrast.Appearance) {
        // Given
        // 承載資訊的文字對比下限
        let textFloor = 4.5
        let backgrounds: [Color] = [.blSurface, .blBackground]
        let contrast = ColorContrast(appearance: appearance)

        // When
        let ratios = backgrounds.map {
            contrast.ratio(.blSecondaryLabel, on: $0)
        }

        // Then
        for ratio in ratios {
            #expect(ratio >= textFloor, "次要標籤色在 \(appearance) 下僅 \(ratio)")
        }
    }

    // spectra-scenario: color-system-foundation / Palette colors respond to increased contrast
    /// 驗證色盤的語意色在開啟提高對比後換成另一組色值，淺色與深色都一樣，不需要 App 判斷
    ///
    /// - Parameter pair: 一般與提高對比的外觀情境
    @Test(arguments: [
        ContrastPair(standard: .light, increased: .lightIncreasedContrast),
        ContrastPair(standard: .dark, increased: .darkIncreasedContrast),
    ])
    func components_開啟提高對比_語意色換成另一組色值(pair: ContrastPair) {
        // Given
        let colors: [(name: String, color: Color)] = [
            ("blAccent", .blAccent),
            ("blGreen", .blGreen),
            ("blRed", .blRed),
            ("blOrange", .blOrange),
            ("blYellow", .blYellow),
            ("blPurple", .blPurple),
            ("blPink", .blPink),
            ("blTeal", .blTeal),
            ("blIndigo", .blIndigo),
        ]
        let standard = ColorContrast(appearance: pair.standard)
        let increased = ColorContrast(appearance: pair.increased)

        // When
        let unchanged = colors.filter {
            standard.components(of: $0.color) == increased.components(of: $0.color)
        }

        // Then
        #expect(unchanged.isEmpty, "\(unchanged.map(\.name)) 在 \(pair.increased) 下沒有改變")
    }
}

// MARK: - Nested Types

extension ContrastComplianceTests {

    /// 同一種外觀的一般與提高對比情境
    struct ContrastPair {

        /// 沒有開啟提高對比的情境
        let standard: ColorContrast.Appearance

        /// 開啟提高對比的情境
        let increased: ColorContrast.Appearance
    }
}

// MARK: - Private Method

private extension ContrastComplianceTests {

    /// 標記的文字與底色，照 `LKBadge` 的配色，LeoKit 沒有公開它們
    ///
    /// - Parameter tone: 標記色調
    /// - Returns: 文字與底色
    func badgeColors(for tone: LKBadgeTone) -> (text: Color, background: Color) {
        switch tone {
        case .neutral:
            (LKColor.textSecondary, LKColor.bgSubtle)

        case .brand:
            (LKColor.brandInk, LKColor.brandSubtle)

        case .success:
            (LKColor.successInk, LKColor.successSubtle)

        case .warning:
            (LKColor.warningInk, LKColor.warningSubtle)

        case .danger:
            (LKColor.dangerInk, LKColor.dangerSubtle)

        case .count:
            (LKColor.textOnDanger, LKColor.danger)
        }
    }
}
