//
//  ScreenTextCollector.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/30.
//

import XCTest

/// 讀出畫面上所有元素的文字
@MainActor
struct ScreenTextCollector {

    // MARK: - Properties

    /// 受測 App
    let app: XCUIApplication
}

// MARK: - Nested Types

extension ScreenTextCollector {

    /// 從畫面讀到的一段文字
    struct ScreenText: Hashable {

        /// 讀到文字的畫面名稱
        let screen: String

        /// 元素的 accessibility identifier，沒有時為空字串
        let identifier: String

        /// 元素的標籤、標題、值或提示文字
        let text: String
    }
}

// MARK: - Internal Method

extension ScreenTextCollector {

    /// 收集畫面上所有元素的文字，逐次向上滑動直到內容不再變化
    ///
    /// - Parameters:
    ///   - screen: 畫面名稱，放進失敗訊息
    ///   - maxSwipes: 最多滑動次數；呈現選單時傳 0，滑動會關閉選單
    /// - Returns: 收集到的文字
    /// - Throws: 無法取得畫面快照時丟出錯誤
    func collectTexts(screen: String, maxSwipes: Int = 6) throws -> Set<ScreenText> {
        var texts: Set<ScreenText> = []
        var previousLayout: [String] = []
        for swipe in 0...maxSwipes {
            let page = try readSnapshot(screen: screen)
            texts.formUnion(page.texts)
            guard swipe < maxSwipes, page.layout != previousLayout else {
                break
            }
            previousLayout = page.layout
            app.swipeUp()
        }
        return texts
    }
}

// MARK: - Private Method

private extension ScreenTextCollector {

    /// 走訪一次畫面快照
    ///
    /// - Parameter screen: 畫面名稱
    /// - Returns: 讀到的文字，以及判斷畫面是否捲動過的文字與位置清單
    /// - Throws: 無法取得畫面快照時丟出錯誤
    func readSnapshot(screen: String) throws -> (texts: Set<ScreenText>, layout: [String]) {
        let root = try app.snapshot()
        var pending: [any XCUIElementSnapshot] = [root]
        var texts: Set<ScreenText> = []
        var layout: [String] = []
        while let element = pending.popLast() {
            // 鍵盤按鍵是系統輸入法提供的文字
            guard element.elementType != .keyboard else {
                continue
            }
            pending.append(contentsOf: element.children.reversed())
            let candidates = [
                element.label,
                element.title,
                element.value as? String ?? "",
                element.placeholderValue ?? "",
            ]
            for text in candidates where !text.isEmpty {
                texts.insert(
                    ScreenText(screen: screen, identifier: element.identifier, text: text)
                )
                layout.append("\(text)|\(element.frame.minY)")
            }
        }
        return (texts, layout)
    }
}
