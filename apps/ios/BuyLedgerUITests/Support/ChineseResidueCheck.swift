//
//  ChineseResidueCheck.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/26.
//

import XCTest

/// 找出畫面上不屬於使用者資料、也不是系統提供的中文字
enum ChineseResidueCheck {}

// MARK: - Properties

private extension ChineseResidueCheck {

    /// 系統替圖示提供的正體中文說明，以圖示名稱為鍵
    static let symbolDescriptions = [
        "arrow.trianglehead.merge": "兩條路徑匯合而成的三角形箭頭",
        "chart.bar.xaxis": "帶有X軸的長條圖",
        "checkmark": "已選取",
        "checkmark.seal": "已驗證",
        "ellipsis.circle.fill": "更多",
        "house.fill": "住家",
        "list.bullet.rectangle.fill": "矩形中的項目符號列表，填滿",
        "magnifyingglass": "搜尋",
        "pencil": "編輯",
        "shippingbox.fill": "紙箱",
        "trash": "垃圾桶",
    ]
}

// MARK: - Nested Types

extension ChineseResidueCheck {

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

extension ChineseResidueCheck {

    /// 收集畫面上所有元素的文字，逐次向上滑動直到內容不再變化
    ///
    /// - Parameters:
    ///   - app: 受測 App
    ///   - screen: 畫面名稱，放進失敗訊息
    ///   - maxSwipes: 最多滑動次數；呈現選單時傳 0，滑動會關閉選單
    /// - Returns: 收集到的文字
    /// - Throws: 無法取得畫面快照時丟出錯誤
    @MainActor
    static func collectTexts(
        in app: XCUIApplication,
        screen: String,
        maxSwipes: Int = 6
    ) throws -> Set<ScreenText> {
        var texts: Set<ScreenText> = []
        var previousLayout: [String] = []
        for swipe in 0...maxSwipes {
            let page = try readSnapshot(of: app, screen: screen)
            texts.formUnion(page.texts)
            guard swipe < maxSwipes, page.layout != previousLayout else {
                break
            }
            previousLayout = page.layout
            app.swipeUp()
        }
        return texts
    }

    /// 比對收集到的文字，扣掉使用者資料與系統文字後不得留下中文字
    ///
    /// - Parameters:
    ///   - texts: 畫面上收集到的文字
    ///   - userContent: 英文介面仍應原樣顯示的使用者資料
    /// - Returns: 沒有殘留時為 `.passed`；沒有任何文字或有殘留時為 `.failed`
    static func verify(
        _ texts: Set<ScreenText>,
        allowing userContent: [String]
    ) -> CheckOutcome {
        guard !texts.isEmpty else {
            return .failed("沒有收集到任何畫面文字")
        }
        let longestFirst = userContent.sorted { $0.count > $1.count }
        let residues = texts
            .filter { !isSystemProvided($0) }
            .filter {
                removing(longestFirst, from: removingStepperAction(from: $0)).contains(where: isHan)
            }
            .map { "[\($0.screen)] \($0.identifier): \($0.text)" }
            .sorted()
        guard residues.isEmpty else {
            return .failed("英文介面出現中文固定文字：\n" + residues.joined(separator: "\n"))
        }
        return .passed
    }
}

// MARK: - Private Method

private extension ChineseResidueCheck {

    /// 走訪一次畫面快照
    ///
    /// - Parameters:
    ///   - app: 受測 App
    ///   - screen: 畫面名稱
    /// - Returns: 讀到的文字，以及判斷畫面是否捲動過的文字與位置清單
    /// - Throws: 無法取得畫面快照時丟出錯誤
    @MainActor
    static func readSnapshot(
        of app: XCUIApplication,
        screen: String
    ) throws -> (texts: Set<ScreenText>, layout: [String]) {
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

    /// 判斷文字是否由系統提供；受測 App 的系統語言固定是正體中文，這些文字不隨 App 內語言改變
    ///
    /// - Parameter screenText: 畫面上讀到的文字
    /// - Returns: 是否為系統提供的文字
    static func isSystemProvided(_ screenText: ScreenText) -> Bool {
        // 返回鍵、側邊欄切換鈕與 Popover 關閉區域由系統命名，依識別碼排除
        let systemIdentifiers = [
            SystemAccessibilityID.backButton,
            SystemAccessibilityID.sidebarToggleButton,
            SystemAccessibilityID.sidebarToggleButtonAlternate,
            SystemAccessibilityID.popoverDismissRegion,
        ]
        if systemIdentifiers.contains(screenText.identifier) {
            return true
        }
        // 系統圖示以圖示名稱為識別碼，兩者都相同才排除，App 自己寫的說明仍會被找出來
        if symbolDescriptions[screenText.identifier] == screenText.text {
            return true
        }
        // 沒有識別碼的系統控制項只在整段文字相同時排除
        let systemTexts = [
            "返回",
            "清除文字",
            "表單控點",
            "一半螢幕",
            "已展開",
            "標籤頁列",
            "工具列",
            "日期選擇器",
            "時間選擇器",
            "日期和時間選擇器",
        ]
        return systemTexts.contains(screenText.text)
            || screenText.text.wholeMatch(of: #/(垂直|水平)?捲軸[,，]\s*\d+\s*頁/#) != nil
            || screenText.text.wholeMatch(of: #/\d+\s*個項目/#) != nil
    }

    /// 去掉系統接在步進器兩個按鈕標籤後面的動作名稱，留下 App 提供的部分
    ///
    /// - Parameter screenText: 畫面上讀到的文字
    /// - Returns: 步進器按鈕去掉動作名稱後的文字，其他元素為原本的文字
    static func removingStepperAction(from screenText: ScreenText) -> String {
        switch screenText.identifier {
        case "Increment":
            screenText.text.replacing(#/[,，]\s*增量$/#, with: "")
        case "Decrement":
            screenText.text.replacing(#/[,，]\s*減量$/#, with: "")
        default:
            screenText.text
        }
    }

    /// 移除文字中的使用者資料；前後緊鄰其他中文字時屬於固定文字的一部分，保留不移除
    ///
    /// - Parameters:
    ///   - userContent: 使用者資料，需由長到短排列
    ///   - text: 原始文字
    /// - Returns: 移除使用者資料後剩下的文字
    static func removing(_ userContent: [String], from text: String) -> String {
        var remainder = text
        for content in userContent {
            var searchStart = remainder.startIndex
            while let range = remainder.range(
                of: content,
                range: searchStart..<remainder.endIndex
            ) {
                let followsHan = range.lowerBound > remainder.startIndex
                    && isHan(remainder[remainder.index(before: range.lowerBound)])
                let precedesHan = range.upperBound < remainder.endIndex
                    && isHan(remainder[range.upperBound])
                if followsHan || precedesHan {
                    searchStart = range.upperBound
                } else {
                    remainder.replaceSubrange(range, with: " ")
                    searchStart = remainder.startIndex
                }
            }
        }
        return remainder
    }

    /// 判斷字元是否為中文字，全形標點不算
    ///
    /// - Parameter character: 要判斷的字元
    /// - Returns: 是否為中文字
    static func isHan(_ character: Character) -> Bool {
        character.unicodeScalars.contains { $0.properties.isIdeographic }
    }
}
