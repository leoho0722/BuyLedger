//
//  CategoryRecord.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/23.
//

import Foundation
import SwiftData

/// SwiftData 持久化的「商品類別主檔」記錄
@Model
final class CategoryRecord {

    // MARK: - Properties

    /// 以類別名稱建立索引，供查詢與更新
    #Index<CategoryRecord>([\.name])

    /// 類別名稱；同時作為 upsert 識別值
    var name: String

    // MARK: - Init

    /// 建立指定名稱的類別記錄
    /// - Parameter name: 類別名稱
    init(name: String) {
        self.name = name
    }
}
