//
//  KeyboardDismissalScanTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation
import Testing

/// 收鍵盤方式的守門：不掛視窗層級手勢、不比對型別名稱，也不在畫面背景掛收鍵盤的手勢
struct KeyboardDismissalScanTests {

    // spectra-scenario: keyboard-dismissal-paths / No non-public identifier matching remains
    /// 驗證正式原始碼沒有 UIKit 手勢辨識器、攔截視窗事件或把型別轉成名稱比對的寫法
    ///
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test
    func windowGestureOccurrences_正式原始碼_沒有視窗手勢與型別名稱比對() throws {
        // Given
        let sources = try SwiftSourceFiles.strippedSources(under: productionRoot)

        // When
        let files = windowGestureOccurrences(in: sources)

        // Then
        #expect(!sources.isEmpty)
        #expect(files == [])
    }

    /// 驗證視窗手勢、視窗事件攔截與各種型別名稱比對都會列出，一般的文字轉換不列出
    @Test
    func windowGestureOccurrences_合成違規原始碼_逐一列出() {
        // Given
        let sources = [
            "Recognizer.swift": "window.addGestureRecognizer(UITapGestureRecognizer())",
            "Delegate.swift": "final class Dismisser: NSObject, UIGestureRecognizerDelegate {}",
            "SendEvent.swift": "override func sendEvent(_ event: UIEvent) {}",
            "ClassName.swift": "let name = NSStringFromClass(type(of: view))",
            "ClassLookup.swift": "let kind: AnyClass? = NSClassFromString(name)",
            "Describing.swift": "String(describing: type(of: view)).hasPrefix(prefix)",
            "Reflecting.swift": "String(reflecting: type(of: view)).contains(keyword)",
            "Allowed.swift": "let text = String(describing: value)",
        ]

        // When
        let files = windowGestureOccurrences(in: sources)

        // Then
        #expect(
            files == [
                "ClassLookup.swift",
                "ClassName.swift",
                "Delegate.swift",
                "Describing.swift",
                "Recognizer.swift",
                "Reflecting.swift",
                "SendEvent.swift",
            ]
        )
    }

    // spectra-scenario: keyboard-dismissal-paths / No background-layer dismissal remains
    /// 驗證正式原始碼沒有掛在背景或覆蓋層的手勢，也沒有用手勢清除焦點
    ///
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test
    func backgroundDismissalOccurrences_正式原始碼_沒有背景層收鍵盤() throws {
        // Given
        let sources = try SwiftSourceFiles.strippedSources(under: productionRoot)

        // When
        let files = backgroundDismissalOccurrences(in: sources)

        // Then
        #expect(!sources.isEmpty)
        #expect(files == [])
    }

    /// 驗證背景層的手勢與以手勢清除焦點都會列出，照片縮放手勢與按鈕清除焦點不列出
    @Test
    func backgroundDismissalOccurrences_合成違規原始碼_逐一列出() {
        // Given
        let sources = [
            "BackgroundClosure.swift": """
                content
                    .background {
                        Color.clear
                            .contentShape(.rect)
                            .onTapGesture {
                                focus = nil
                            }
                    }
                """,
            "BackgroundArgument.swift": """
                content.background(Color.clear.onTapGesture { close() })
                """,
            "ScreenRoot.swift": """
                Form {
                    fields
                }
                .onTapGesture {
                    host.focusedField = nil
                }
                """,
            "GestureModifier.swift": """
                content.simultaneousGesture(
                    TapGesture().onEnded {
                        isFocused = false
                    }
                )
                """,
            "Responder.swift": """
                content.onTapGesture {
                    UIApplication.shared.sendAction(
                        #selector(UIResponder.resignFirstResponder),
                        to: nil,
                        from: nil,
                        for: nil
                    )
                }
                """,
            "PhotoZoom.swift": """
                image
                    .onTapGesture(count: 2) {
                        toggleZoom()
                    }
                    .onChange(of: page) {
                        focusedField = nil
                    }
                """,
            "Toolbar.swift": """
                content
                    .background(Color.clear)
                    .toolbar {
                        Button(title) { focusedField = nil }
                    }
                """,
        ]

        // When
        let files = backgroundDismissalOccurrences(in: sources)

        // Then
        #expect(
            files == [
                "BackgroundArgument.swift",
                "BackgroundClosure.swift",
                "GestureModifier.swift",
                "Responder.swift",
                "ScreenRoot.swift",
            ]
        )
    }
}

// MARK: - Private Method

private extension KeyboardDismissalScanTests {

    /// App target 的掃描目錄
    var productionRoot: URL {
        TestPaths.iosRoot.appending(path: "BuyLedger")
    }

    /// 使用 UIKit 手勢辨識器、攔截視窗事件或把型別轉成名稱的原始檔
    ///
    /// - Parameter sources: 以相對路徑為鍵、去掉註解與字串的原始碼
    /// - Returns: 依路徑排序的檔案
    func windowGestureOccurrences(in sources: [String: String]) -> [String] {
        sources
            .filter { _, code in
                code.contains(/GestureRecognizer/)
                    || code.contains(/override\s+func\s+sendEvent/)
                    || code.contains(/NSClassFromString|NSStringFromClass|class_getName/)
                    || code.contains(/String\s*\(\s*(?:describing|reflecting)\s*:\s*type\s*\(/)
            }
            .keys
            .sorted()
    }

    /// 在背景或覆蓋層掛手勢，或以手勢清除焦點、結束編輯的原始檔
    ///
    /// - Parameter sources: 以相對路徑為鍵、去掉註解與字串的原始碼
    /// - Returns: 依路徑排序的檔案
    func backgroundDismissalOccurrences(in sources: [String: String]) -> [String] {
        let gesture = /\.onTapGesture|\.onLongPressGesture|(?:Tap|Drag|LongPress)Gesture\s*\(/
        let layer = /\.(?:background|overlay)\s*[\(\{]/
        let dismissal = /[Ff]ocus[A-Za-z0-9_.]*\s*=\s*(?:nil|false)|resignFirstResponder|endEditing/
        return sources
            .filter { _, code in
                code.matches(of: layer).contains { match in
                    span(in: code, from: match.range.lowerBound).contains(gesture)
                } || code.matches(of: gesture).contains { match in
                    span(in: code, from: match.range.lowerBound).contains(dismissal)
                }
            }
            .keys
            .sorted()
    }

    /// 取出一個呼叫的引數與閉包，手勢接著的 `onChanged`、`onEnded` 一併納入
    ///
    /// - Parameters:
    ///   - code: 去掉註解與字串的原始碼
    ///   - start: 呼叫的起點
    /// - Returns: 起點到最後一個配對括號的內容；括號沒有配對時到結尾
    func span(in code: String, from start: String.Index) -> Substring {
        var depth = 0
        var index = start
        while index < code.endIndex {
            let character = code[index]
            if character == "(" || character == "{" {
                depth += 1
            } else if character == ")" || character == "}" {
                depth -= 1
                let rest = code[code.index(after: index)...].drop(while: \.isWhitespace)
                let isContinued = rest.first == "{"
                    || rest.hasPrefix(".onChanged")
                    || rest.hasPrefix(".onEnded")
                if depth <= 0, !isContinued {
                    return code[start...index]
                }
            }
            index = code.index(after: index)
        }
        return code[start...]
    }
}
