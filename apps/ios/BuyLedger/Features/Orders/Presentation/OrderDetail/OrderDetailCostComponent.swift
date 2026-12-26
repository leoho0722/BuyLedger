//
//  OrderDetailCostComponent.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 成本拆解的一個項目
struct OrderDetailCostComponent: Equatable, Identifiable, Sendable {

    // MARK: - Properties

    /// 項目的識別字串，固定項目與同名的費用項目不會相同
    let id: String

    /// 項目的種類，標題與色調由它決定
    let kind: Kind

    /// 金額 (NT$)，共用模組交出的字串讀不懂時為 `nil`
    let amount: Decimal?
}

// MARK: - Init

extension OrderDetailCostComponent {

    /// 由共用模組的成本項目建立
    ///
    /// - Parameters:
    ///   - component: 共用模組的成本項目
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(
        _ component: SharedPresentation.orderdetail.OrderDetailCostComponent,
        reader: SharedFieldReader
    ) {
        self.init(
            id: component.identifier,
            kind: Kind(component),
            amount: reader.decimal(component.amount, field: "costBreakdown.components.amount")
        )
    }
}

// MARK: - Nested Types

extension OrderDetailCostComponent {

    /// 成本項目的種類
    enum Kind: Equatable, Sendable {

        /// 商品成本
        case itemCost

        /// 國內運費
        case domesticShipping

        /// 國際運費
        case internationalShipping

        /// 來源國當地運費
        case foreignDomesticShipping

        /// 費用項目
        ///
        /// - Parameters:
        ///   - name: 使用者輸入的費用名稱，原樣顯示
        ///   - index: 在列出的費用中的位置，從 0 起算
        case fee(name: String, index: Int)
    }

    /// 成本項目使用的語意色調，由畫面轉成色盤顏色
    enum Tone: Equatable, Sendable {

        /// 商品成本的強調色調
        case accent

        /// 費用項目輪流使用的第一個色調
        case orange

        /// 費用項目輪流使用的第二個色調
        case teal

        /// 費用項目輪流使用的第三個色調
        case purple

        /// 國內運費的靛色色調
        case indigo

        /// 國際運費的粉紅色色調
        case pink

        /// 來源國當地運費的黃色色調
        case yellow
    }
}

extension OrderDetailCostComponent.Kind {

    /// 由共用模組的成本項目取得種類
    ///
    /// 列出每個種類、沒有 `default`，共用模組新增種類時編譯失敗
    ///
    /// - Parameter component: 共用模組的成本項目，費用項目一定帶有名稱與位置
    init(_ component: SharedPresentation.orderdetail.OrderDetailCostComponent) {
        switch component.kind {
        case .ITEM_COST:
            self = .itemCost

        case .DOMESTIC_SHIPPING:
            self = .domesticShipping

        case .INTERNATIONAL_SHIPPING:
            self = .internationalShipping

        case .FOREIGN_DOMESTIC_SHIPPING:
            self = .foreignDomesticShipping

        case .FEE:
            self = .fee(name: component.feeName ?? "", index: Int(component.feeIndex ?? 0))
        }
    }
}

// MARK: - Computed Properties

extension OrderDetailCostComponent {

    /// 項目的色調；費用項目依位置輪流使用橘、藍綠、紫，超過三項時重複
    var tone: Tone {
        switch kind {
        case .itemCost:
            return .accent

        case .domesticShipping:
            return .indigo

        case .internationalShipping:
            return .pink

        case .foreignDomesticShipping:
            return .yellow

        case .fee(_, let index):
            // 寫出型別前綴：陣列內的前置點色調名稱會被色相掃描當成系統色
            let rotation = [Tone.orange, Tone.teal, Tone.purple]
            return rotation[index % rotation.count]
        }
    }
}

// MARK: - Internal Method

extension OrderDetailCostComponent {

    /// 項目的名稱；固定項目依 App 語言翻譯，費用項目是使用者資料、原樣使用
    ///
    /// - Parameter locale: App 顯示語言對應的 `locale`
    /// - Returns: 圖例與朗讀使用的名稱
    func title(locale: Locale) -> String {
        let resource: LocalizedStringResource
        switch kind {
        case .itemCost:
            resource = "orders.detail.label.itemCost"

        case .domesticShipping:
            resource = "orders.detail.label.localShipping"

        case .internationalShipping:
            resource = "orders.detail.label.internationalShipping"

        case .foreignDomesticShipping:
            resource = "orders.detail.label.foreignLocalShipping"

        case .fee(let name, _):
            return name
        }
        return AppLanguage.resolve(resource, locale: locale)
    }
}
