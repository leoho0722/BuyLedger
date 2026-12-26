//
//  QuoteBreakdownItem.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 成本拆解卡的一列：種類識別、標題、金額、占比與語意色調
struct QuoteBreakdownItem: Equatable, Identifiable, Sendable {

    // MARK: - Properties

    /// 以成本明細種類的識別字串作為穩定識別值
    let id: String

    /// 拆解項目的標題，區分 catalog key 與使用者資料
    let title: Title

    /// 拆解項目金額 TWD，讀不懂時為 `nil`
    let value: Decimal?

    /// 占總成本的比例，只用於長條
    let share: Double

    /// 畫面應使用的色調
    let tone: Tone
}

// MARK: - Init

extension QuoteBreakdownItem {

    /// 由共用模組的一項成本建立，標題與色調依成本的種類決定
    ///
    /// - Parameters:
    ///   - line: 共用模組的一項成本
    ///   - feeIndex: 費用項目在明細順序中的位置，從 0 起算；固定區塊不使用
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(
        _ line: SharedPresentation.quote.QuoteCostLine,
        feeIndex: Int,
        reader: SharedFieldReader
    ) {
        id = line.id
        value = reader.decimal(line.amountTwd, field: "costLines.amountTwd")
        share = line.share
        switch line.kind.sealedType() {
        case .itemCost:
            title = .catalog("orders.detail.label.itemCost")
            tone = .accent

        case .domesticShipping:
            title = .catalog("quote.calculator.label.domesticShipping")
            tone = .indigo

        case .internationalShipping:
            title = .catalog("orders.detail.label.internationalShipping")
            tone = .purple

        case .foreignDomesticShipping:
            title = .catalog("quote.calculator.label.localShipping")
            tone = .teal

        case .fee(let fee):
            title = .verbatim(fee.value.name)
            tone = .feeTone(at: feeIndex)
        }
    }
}

// MARK: - Nested Types

extension QuoteBreakdownItem {

    /// 拆解項目的標題，固定區塊是 catalog key，費用項目是使用者資料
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

    /// 拆解項目使用的語意色調，由畫面轉成色盤顏色
    enum Tone: Equatable, Sendable {

        /// 商品成本的強調色調
        case accent

        /// 國內運費的靛色色調
        case indigo

        /// 國際運費的紫色色調
        case purple

        /// 來源國當地運費的藍綠色調
        case teal

        /// 費用項目輪流使用的第一個色調
        case orange

        /// 費用項目輪流使用的第二個色調
        case pink

        /// 費用項目輪流使用的第三個色調
        case yellow

        /// 依費用項目在明細順序中的位置取得色調，依序輪流使用橘、粉紅、黃，超過三項時重複
        ///
        /// - Parameter index: 費用項目的位置，從 0 起算
        /// - Returns: 該位置的費用色調
        static func feeTone(at index: Int) -> Tone {
            // 寫出型別前綴：陣列內的前置點色調名稱會被色相掃描當成系統色
            let rotation = [Tone.orange, Tone.pink, Tone.yellow]
            return rotation[index % rotation.count]
        }
    }
}
