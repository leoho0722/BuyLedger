//
//  InsightsCostSegment.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/16.
//

import Foundation

/// 成本結構的單一區塊
struct InsightsCostSegment: Equatable {

    // MARK: - Properties

    /// 區塊的種類，固定區塊與費用項目分開，識別值由它導出
    let kind: OrderSummary.CostKind

    /// 顯示在圖例的標題，固定區塊是 catalog key，費用項目是使用者資料
    let title: Title

    /// 此區塊的金額
    let value: Decimal

    /// 畫面依此換算顏色的語意色調
    let tone: Tone
}

// MARK: - Nested Types

extension InsightsCostSegment {

    /// 區塊標題，固定區塊是 catalog key，費用項目是使用者輸入的名稱
    enum Title: Equatable, Sendable {

        /// 固定區塊的標題，以 catalog key 攜帶，隨 App 語言翻譯
        ///
        /// - Parameter resource: 標題的 catalog key
        case catalog(LocalizedStringResource)

        /// 費用項目的標題，是使用者輸入的名稱，原樣顯示、不查翻譯
        ///
        /// - Parameter name: 費用名稱
        case verbatim(String)
    }

    /// 成本區塊的語意色調，由畫面轉成色盤顏色
    enum Tone: Equatable, Sendable {

        /// 商品金額的強調色調
        case accent

        /// 國內運費的藍綠色色調
        case teal

        /// 國際運費的紫色色調
        case purple

        /// 來源國當地運費的靛色色調
        case indigo

        /// 費用項目輪流使用的第一個色調
        case orange

        /// 費用項目輪流使用的第二個色調
        case pink

        /// 費用項目輪流使用的第三個色調
        case yellow

        /// 依費用項目在名稱排序中的位置取得色調，依序輪流使用橘、粉、黃，超過三項時重複
        ///
        /// - Parameter index: 費用項目在名稱排序中的位置，從 0 起算
        /// - Returns: 該位置的費用色調
        static func feeTone(at index: Int) -> Tone {
            // 寫出型別前綴：陣列內的前置點色調名稱會被色相掃描當成系統色
            let rotation = [Tone.orange, Tone.pink, Tone.yellow]
            return rotation[index % rotation.count]
        }
    }
}
