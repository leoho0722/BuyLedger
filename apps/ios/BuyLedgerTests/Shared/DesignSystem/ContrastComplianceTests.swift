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

    // MARK: - Properties

    /// 承載資訊的文字對比下限
    private static let textFloor = 4.5

    /// 所有需要驗證的外觀情境
    private static let appearances = ColorContrast.Appearance.allCases

    /// 驗證狀態膠囊文字疊在膠囊底色上，每種語意色軌與外觀情境都達到文字對比下限
    ///
    /// - Parameters:
    ///   - tone: 要驗證的語意色軌
    ///   - appearance: 要驗證的外觀情境
    @Test(arguments: BLTone.allCases, ColorContrast.Appearance.allCases)
    func onSurface_膠囊文字疊在膠囊底色_對比達文字下限(tone: BLTone, appearance: ColorContrast.Appearance) {
        // Given
        let text = tone.onSurface
        let background = tone.background

        // When
        let ratio = ColorContrast.ratio(text, on: background, appearance: appearance)

        // Then
        #expect(ratio >= Self.textFloor, "\(tone) 膠囊文字在 \(appearance) 下僅 \(ratio)")
    }

    /// 驗證計數徽章數字疊在實心底色上，每種語意色軌與外觀情境都達到文字對比下限
    ///
    /// - Parameters:
    ///   - tone: 要驗證的語意色軌
    ///   - appearance: 要驗證的外觀情境
    @Test(arguments: BLTone.allCases, ColorContrast.Appearance.allCases)
    func onIndicator_計數徽章數字疊在實心底_對比達文字下限(tone: BLTone, appearance: ColorContrast.Appearance) {
        // Given
        let numeral = tone.onIndicator
        let indicator = tone.indicator

        // When
        let ratio = ColorContrast.ratio(numeral, on: indicator, appearance: appearance)

        // Then
        #expect(ratio >= Self.textFloor, "\(tone) 計數徽章數字在 \(appearance) 下僅 \(ratio)")
    }

    /// 驗證表面文字疊在卡片表面上，每種語意色軌與外觀情境都達到文字對比下限
    ///
    /// - Parameters:
    ///   - tone: 要驗證的語意色軌
    ///   - appearance: 要驗證的外觀情境
    @Test(arguments: BLTone.allCases, ColorContrast.Appearance.allCases)
    func onSurface_文字疊在卡片表面_對比達文字下限(tone: BLTone, appearance: ColorContrast.Appearance) {
        // Given
        let text = tone.onSurface
        let surface = Color.blSurface

        // When
        let ratio = ColorContrast.ratio(text, on: surface, appearance: appearance)

        // Then
        #expect(ratio >= Self.textFloor, "\(tone) 表面文字疊在卡片上在 \(appearance) 下僅 \(ratio)")
    }

    // spectra-scenario: design-system-color-contrast / Increased contrast is honored
    /// 驗證開啟提高對比時，每種語意色軌的表面文字在淺色與深色外觀都換成高對比的色值
    ///
    /// - Parameter tone: 要驗證的語意色軌
    @Test(arguments: BLTone.allCases)
    func onSurface_開啟提高對比_換成高對比的色值(tone: BLTone) {
        // Given
        let text = tone.onSurface

        // When
        let light = ColorContrast.components(of: text, appearance: .light)
        let lightIncreased = ColorContrast.components(of: text, appearance: .lightIncreasedContrast)
        let dark = ColorContrast.components(of: text, appearance: .dark)
        let darkIncreased = ColorContrast.components(of: text, appearance: .darkIncreasedContrast)

        // Then
        #expect(lightIncreased != light, "\(tone) 在淺色外觀沒有高對比的色值")
        #expect(darkIncreased != dark, "\(tone) 在深色外觀沒有高對比的色值")
    }

    /// 驗證已套 LeoKit 的畫面用到的文字與底色組合，每個外觀情境都達到文字對比下限
    ///
    /// LeoKit 的顏色沒有高對比的色值，開啟提高對比時以一般色值達到下限
    ///
    /// - Parameter appearance: 要驗證的外觀情境
    @Test(arguments: ColorContrast.Appearance.allCases)
    func text_LeoKit文字疊在底色_對比達文字下限(appearance: ColorContrast.Appearance) {
        // Given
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
                    .blPlainBackground,
                    .blSurface,
                ]
            ),
            (
                "品牌色文字",
                LKColor.brandInk,
                [LKColor.bgSurface, LKColor.bgCanvas, LKColor.brandSubtle, .blSurface]
            ),
            ("品牌色按鈕", LKColor.brand, [LKColor.bgSurface, LKColor.bgCanvas, LKColor.warningSubtle]),
            ("品牌底色上的文字", LKColor.textOnBrand, [LKColor.brand]),
            ("成功或上升", LKColor.successInk, [LKColor.bgSurface, LKColor.successSubtle, .blSurface]),
            ("錯誤或下降", LKColor.dangerInk, [LKColor.bgSurface, .blSurface]),
            ("警告", LKColor.warningInk, [LKColor.warningSubtle]),
        ]

        for combination in combinations {
            for background in combination.backgrounds {
                // When
                let ratio = ColorContrast.ratio(
                    combination.text,
                    on: background,
                    appearance: appearance
                )

                // Then
                #expect(
                    ratio >= Self.textFloor,
                    "\(combination.name)疊在 \(background) 上，在 \(appearance) 下僅 \(ratio)"
                )
            }
        }
    }

    /// 驗證清單中選取的列，文字疊在選取的底色與卡片上，每個外觀情境都達到文字對比下限
    ///
    /// - Parameter appearance: 要驗證的外觀情境
    @Test(arguments: ColorContrast.Appearance.allCases)
    func text_疊在選取的列_對比達文字下限(appearance: ColorContrast.Appearance) {
        // Given
        let layers = [LKColor.brand.opacity(LKOpacity.opacitySelectedLayer), LKColor.bgSurface]

        // When
        let primary = ColorContrast.ratio(LKColor.textPrimary, on: layers, appearance: appearance)
        let secondary = ColorContrast.ratio(
            LKColor.textSecondary,
            on: layers,
            appearance: appearance
        )

        // Then
        #expect(primary >= Self.textFloor, "主要文字在 \(appearance) 下僅 \(primary)")
        #expect(secondary >= Self.textFloor, "次要文字在 \(appearance) 下僅 \(secondary)")
    }

    /// 驗證已套 LeoKit 的畫面單獨表達意義的圖形，每個外觀情境都達到圖形對比下限
    ///
    /// - Parameter appearance: 要驗證的外觀情境
    @Test(arguments: ColorContrast.Appearance.allCases)
    func graphic_LeoKit圖形疊在底色_對比達圖形下限(appearance: ColorContrast.Appearance) {
        // Given
        let deleteIcon = LKColor.danger
        let buttonBorder = LKColor.borderControl

        // When
        let deleteRatio = ColorContrast.ratio(
            deleteIcon,
            on: LKColor.bgSurface,
            appearance: appearance
        )
        let borderRatio = ColorContrast.ratio(
            buttonBorder,
            on: LKColor.bgCanvas,
            appearance: appearance
        )

        // Then
        #expect(deleteRatio >= 3, "刪除圖示在 \(appearance) 下僅 \(deleteRatio)")
        #expect(borderRatio >= 3, "按鈕外框在 \(appearance) 下僅 \(borderRatio)")
    }

    // spectra-scenario: design-system-color-contrast / Customer rank badge is legible at every rank
    /// 驗證前三名的名次疊在標記底色與卡片上，每個名次與外觀情境都達到文字對比下限
    ///
    /// 數字與底色照 `LKBadge` 0.3.0 的配色，LeoKit 沒有公開它們
    ///
    /// - Parameters:
    ///   - rank: 要驗證的名次
    ///   - appearance: 要驗證的外觀情境
    @Test(arguments: [1, 2, 3], ColorContrast.Appearance.allCases)
    func rankTone_名次疊在標記底色_對比達文字下限(rank: Int, appearance: ColorContrast.Appearance) {
        // Given
        let tone = CustomerTopCard.badgeTone(forRank: rank)
        let numeral: Color
        let background: Color
        switch tone {
        case .brand:
            numeral = LKColor.brandInk
            background = LKColor.brandSubtle

        case .neutral:
            numeral = LKColor.textSecondary
            background = LKColor.bgSubtle

        default:
            Issue.record("第 \(rank) 名用了沒有驗證過對比的色調 \(tone)")
            return
        }

        // When
        let ratio = ColorContrast.ratio(
            numeral,
            on: [background, LKColor.bgSurface],
            appearance: appearance
        )

        // Then
        #expect(ratio >= Self.textFloor, "第 \(rank) 名在 \(appearance) 下僅 \(ratio)")
    }

    /// 驗證熱力圖各級的數字疊在該級底色上，每級與外觀情境都達到文字對比下限
    ///
    /// - Parameters:
    ///   - depth: 要驗證的熱力圖級數
    ///   - appearance: 要驗證的外觀情境
    @Test(arguments: BLHeatmapDepth.allCases, ColorContrast.Appearance.allCases)
    func numeral_熱力圖數字疊在底色_對比達文字下限(depth: BLHeatmapDepth, appearance: ColorContrast.Appearance) {
        // Given
        let numeral = depth.numeral
        let background = depth.background

        // When
        let ratio = ColorContrast.ratio(numeral, on: background, appearance: appearance)

        // Then
        #expect(ratio >= Self.textFloor, "熱力圖第 \(depth.rawValue) 級數字在 \(appearance) 下僅 \(ratio)")
    }

    /// 驗證熱力圖相鄰兩級的底色對比至少為 1.2，肉眼可分辨深淺
    ///
    /// - Parameter appearance: 要驗證的外觀情境
    @Test(arguments: ColorContrast.Appearance.allCases)
    func background_相鄰熱力圖級數_底色可目視區分(appearance: ColorContrast.Appearance) {
        // Given
        let levels = BLHeatmapDepth.allCases

        // When
        let ratios = zip(levels, levels.dropFirst()).map { lower, upper in
            ColorContrast.ratio(lower.background, on: upper.background, appearance: appearance)
        }

        // Then
        for (index, ratio) in ratios.enumerated() {
            #expect(
                ratio >= 1.2,
                "熱力圖第 \(levels[index].rawValue) 與第 \(levels[index + 1].rawValue) 級底色在 \(appearance) 下僅差 \(ratio)"
            )
        }
    }

    /// 驗證頭像白色縮寫在色輪八個代表色相與黃綠區段的漸層上，都達到文字對比下限
    ///
    /// - Parameter hue: 要驗證的色相
    @Test(arguments: [0.0, 0.125, 0.166, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875])
    @MainActor
    func gradientColors_代表色相的頭像漸層_白色縮寫達文字對比下限(hue: Double) {
        // Given
        let colors = BLAvatar.gradientColors(forHue: hue)

        // When
        let ratios = Self.appearances.map { appearance in
            colors.map {
                ColorContrast.ratio(.white, on: $0, appearance: appearance)
            }
        }

        // Then
        for (appearance, appearanceRatios) in zip(Self.appearances, ratios) {
            for ratio in appearanceRatios {
                #expect(ratio >= Self.textFloor, "色相 \(hue) 的頭像縮寫在 \(appearance) 下僅 \(ratio)")
            }
        }
    }

    /// 驗證彩底主卡的白字疊在漸層兩端時，每種外觀情境都達到文字對比下限
    ///
    /// - Parameter appearance: 要驗證的外觀情境
    @Test(arguments: ColorContrast.Appearance.allCases)
    @MainActor
    func gradientColors_彩底主卡漸層兩端_白字達文字對比下限(appearance: ColorContrast.Appearance) {
        // Given
        let ends = BLHeroCardBackground.gradientColors

        // When
        let ratios = ends.map {
            ColorContrast.ratio(.white, on: $0, appearance: appearance)
        }

        // Then
        for ratio in ratios {
            #expect(ratio >= Self.textFloor, "主卡白字在 \(appearance) 下對漸層端僅 \(ratio)")
        }
    }

    /// 驗證每個具名色彩資源都解析到資源，而非靜默回退成系統預設色
    ///
    /// - Parameter appearance: 要驗證的外觀情境
    @Test(arguments: ColorContrast.Appearance.allCases)
    @MainActor
    func components_所有具名色彩資源_皆解析到資源而非系統預設色(appearance: ColorContrast.Appearance) {
        // Given
        let fallback = ColorContrast.components(
            of: Color("BLToneResourceThatDoesNotExist", bundle: .assets),
            appearance: appearance
        )
        var resources: [(name: String, color: Color)] = [
            ("BLHeroGradientStart", BLHeroCardBackground.gradientColors[0]),
            ("BLHeroGradientEnd", BLHeroCardBackground.gradientColors[1]),
        ]
        for tone in BLTone.allCases {
            resources.append(("\(tone) onSurface", tone.onSurface))
            resources.append(("\(tone) background", tone.background))
            resources.append(("\(tone) indicator", tone.indicator))
            resources.append(("\(tone) onIndicator", tone.onIndicator))
        }
        for depth in BLHeatmapDepth.allCases {
            resources.append(("熱力圖第 \(depth.rawValue) 級底色", depth.background))
            resources.append(("熱力圖第 \(depth.rawValue) 級數字", depth.numeral))
        }

        // When
        let resolved = resources.map {
            ($0.name, ColorContrast.components(of: $0.color, appearance: appearance))
        }

        // Then
        for (name, components) in resolved {
            #expect(components != fallback, "\(name) 在 \(appearance) 下回退為系統預設色，代表具名資源沒有解析到")
        }
    }

    /// 驗證改走次要標籤色的圖表軸標籤與區段標題，疊在三種背景上都達到文字對比下限
    ///
    /// - Parameter appearance: 要驗證的外觀情境
    @Test(arguments: ColorContrast.Appearance.allCases)
    func blSecondaryLabel_疊在三種背景_對比達文字下限(appearance: ColorContrast.Appearance) {
        // Given
        let backgrounds: [Color] = [.blSurface, .blBackground, .blSecondaryBackground]

        // When
        let ratios = backgrounds.map {
            ColorContrast.ratio(.blSecondaryLabel, on: $0, appearance: appearance)
        }

        // Then
        for ratio in ratios {
            #expect(ratio >= Self.textFloor, "次要標籤色在 \(appearance) 下僅 \(ratio)")
        }
    }

    /// 驗證兩個不同的姓名對應到不同的頭像色相
    @Test
    @MainActor
    func hueValue_兩個不同姓名_色相不同() {
        // Given
        let firstName = "王小明"
        let secondName = "李大華"

        // When
        let firstHue = BLAvatar.hueValue(for: firstName)
        let secondHue = BLAvatar.hueValue(for: secondName)

        // Then
        #expect(firstHue != secondHue)
    }
}
