//
//  ChineseResidueCheck.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/26.
//

import XCTest

/// 找出畫面上不屬於使用者資料、也不是系統提供的中文字
struct ChineseResidueCheck {

    // MARK: - Properties

    /// 英文介面仍應原樣顯示的使用者資料，由長到短排列
    private let userContent: [String]

    // MARK: - Init

    /// 建立允許畫面出現指定使用者資料的檢查
    ///
    /// - Parameter userContent: 英文介面仍應原樣顯示的使用者資料
    init(allowing userContent: [String]) {
        self.userContent = userContent.sorted { $0.count > $1.count }
    }
}

// MARK: - Internal Method

extension ChineseResidueCheck {

    /// 比對收集到的文字，扣掉使用者資料與系統文字後不得留下中文字
    ///
    /// - Parameter texts: 畫面上收集到的文字
    /// - Returns: 沒有殘留時為 `.passed`；沒有任何文字或有殘留時為 `.failed`
    func verify(_ texts: Set<ScreenTextCollector.ScreenText>) -> CheckOutcome {
        guard !texts.isEmpty else {
            return .failed("沒有收集到任何畫面文字")
        }
        let residues = texts
            .filter { !isSystemProvided($0) }
            .filter {
                removingUserContent(from: removingStepperAction(from: $0)).contains(where: isHan)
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

    /// 判斷文字是否由系統提供；受測 App 的系統語言固定是正體中文，這些文字不隨 App 內語言改變
    ///
    /// - Parameter screenText: 畫面上讀到的文字
    /// - Returns: 是否為系統提供的文字
    func isSystemProvided(_ screenText: ScreenTextCollector.ScreenText) -> Bool {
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
        // 系統替圖示提供的正體中文說明，以圖示名稱為鍵
        let symbolDescriptions = [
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
    func removingStepperAction(from screenText: ScreenTextCollector.ScreenText) -> String {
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
    /// - Parameter text: 原始文字
    /// - Returns: 移除使用者資料後剩下的文字
    func removingUserContent(from text: String) -> String {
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
    func isHan(_ character: Character) -> Bool {
        character.unicodeScalars.contains { $0.properties.isIdeographic }
    }
}
