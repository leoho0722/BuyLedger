//
//  SystemComponentScanTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation
import Testing

/// 系統元件已提供的能力不重做的守門：不手刻分段控制項，也不以量測容器自行畫進度條
struct SystemComponentScanTests {

    // MARK: - Properties

    /// 唯一允許自行畫軌道與填色的系統進度樣式，相對於 App 原始碼目錄的路徑
    private let progressStylePath =
        "Shared/DesignSystem/Components/Progress/BLProgressViewStyle.swift"

    // spectra-scenario: system-component-preference / Hand-built segmented control is removed
    /// 驗證正式原始碼沒有手刻分段控制項的定義或呼叫
    ///
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test
    func segmentedControlOccurrences_正式原始碼_沒有手刻分段控制項() throws {
        // Given
        let sources = try SwiftSourceFiles.strippedSources(under: productionRoot)

        // When
        let files = segmentedControlOccurrences(in: sources)

        // Then
        #expect(!sources.isEmpty)
        #expect(files == [])
    }

    /// 驗證手刻型別的定義、呼叫與改名後的定義都會列出，系統分段選擇器不列出
    @Test
    func segmentedControlOccurrences_合成違規原始碼_逐一列出() {
        // Given
        let sources = [
            "Definition.swift": "struct BLSegmentedControl<Option: Hashable>: View {}",
            "Call.swift": "BLSegmentedControl(options: options, selection: $selection)",
            "Renamed.swift": "struct RangeSegmentedPicker: View {}",
            "System.swift": "Picker(title, selection: $selection) {}.pickerStyle(.segmented)",
            "Platform.swift": "let control = UISegmentedControl()",
        ]

        // When
        let files = segmentedControlOccurrences(in: sources)

        // Then
        #expect(files == ["Call.swift", "Definition.swift", "Renamed.swift"])
    }

    // spectra-scenario: system-component-preference / Inline progress drawing is also a reimplementation
    /// 驗證正式原始碼只有系統進度樣式在量測容器裡依比例畫形狀，且掃描確實認得出這個樣式檔
    ///
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test
    func trackAndFillOccurrences_正式原始碼_只有系統進度樣式() throws {
        // Given
        let sources = try SwiftSourceFiles.strippedSources(under: productionRoot)

        // When
        let files = trackAndFillOccurrences(in: sources)

        // Then
        #expect(files == [progressStylePath])
    }

    /// 驗證各種量測後依比例填色的寫法都會列出，裝飾形狀、版面寬度與折線圖不列出
    @Test
    func trackAndFillOccurrences_合成違規原始碼_逐一列出() {
        // Given
        let sources = [
            "Inline.swift": """
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(track)
                        Capsule().frame(width: proxy.size.width * progress)
                    }
                }
                """,
            "Overlay.swift": """
                Capsule()
                    .fill(track)
                    .overlay(alignment: .leading) {
                        GeometryReader { proxy in
                            Capsule().frame(width: proxy.size.width * ratio)
                        }
                    }
                """,
            "LocalWidth.swift": """
                GeometryReader { proxy in
                    let filled = proxy.size.width * fraction
                    RoundedRectangle(cornerRadius: 3).frame(width: filled)
                }
                """,
            "Relative.swift": """
                Rectangle()
                    .containerRelativeFrame(.horizontal) { length, _ in
                        length * fraction
                    }
                """,
            "Decoration.swift": """
                Text(title)
                    .background(Capsule().fill(color))
                    .frame(width: unit * 2)
                """,
            "Layout.swift": """
                GeometryReader { proxy in
                    content
                        .frame(width: min(proxy.size.width, readableWidth))
                        .contentShape(Rectangle())
                }
                """,
            "LineChart.swift": """
                GeometryReader { proxy in
                    Path { $0.addLine(to: CGPoint(x: proxy.size.width * step, y: 0)) }
                }
                """,
        ]

        // When
        let files = trackAndFillOccurrences(in: sources)

        // Then
        #expect(
            files == ["Inline.swift", "LocalWidth.swift", "Overlay.swift", "Relative.swift"]
        )
    }
}

// MARK: - Private Method

private extension SystemComponentScanTests {

    /// App target 的掃描目錄
    var productionRoot: URL {
        TestPaths.iosRoot.appending(path: "BuyLedger")
    }

    /// 定義或呼叫手刻分段控制項的原始檔
    ///
    /// - Parameter sources: 以相對路徑為鍵、去掉註解與字串的原始碼
    /// - Returns: 依路徑排序的檔案
    func segmentedControlOccurrences(in sources: [String: String]) -> [String] {
        sources
            .filter { _, code in
                code.contains(/(?:^|[^A-Za-z0-9_])BLSegmentedControl(?![A-Za-z0-9_])/)
                    || code.contains(/(?:struct|class)\s+[A-Za-z0-9_]*Segmented/)
            }
            .keys
            .sorted()
    }

    /// 在使用量測容器的原始檔裡，依量到的尺寸按比例決定形狀大小的檔案
    ///
    /// - Parameter sources: 以相對路徑為鍵、去掉註解與字串的原始碼
    /// - Returns: 依路徑排序的檔案
    func trackAndFillOccurrences(in sources: [String: String]) -> [String] {
        let container = /GeometryReader|onGeometryChange|containerRelativeFrame/
        let shape = /(?:Capsule|Rectangle|RoundedRectangle)\s*\(/
        let proportion = /(?:[wW]idth|[hH]eight):[^,)\n]*\*/
        let measuredProportion = /size\.(?:width|height)\s*\*/
        let relativeProportion = /containerRelativeFrame\([^)]*\)\s*\{[^}]*\*/
        return sources
            .filter { _, code in
                code.contains(container)
                    && code.contains(shape)
                    && (code.contains(proportion)
                        || code.contains(measuredProportion)
                        || code.contains(relativeProportion))
            }
            .keys
            .sorted()
    }
}
