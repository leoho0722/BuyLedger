//
//  OrderSourceRecord.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/23.
//

import Foundation
import SwiftData

/// SwiftData 持久化的「訂單來源主檔」記錄
@Model
final class OrderSourceRecord {

    // MARK: - Properties

    /// 以訂單來源名稱建立索引，供查詢與更新
    #Index<OrderSourceRecord>([\.name])

    /// 訂單來源名稱；同時作為 upsert 識別值
    var name: String

    /// 此訂單來源的費用項目值；帶 default 空陣列走 SwiftData lightweight 補欄位
    var fees: [PersistedFeeItemValue] = []

    /// 此訂單來源接受的付款方式與各自的費用；帶 default 空陣列走 SwiftData lightweight 補欄位
    var acceptedPaymentMethods: [PersistedAcceptedPaymentMethod] = []

    // MARK: - Init

    /// 建立指定名稱的訂單來源記錄
    ///
    /// - Parameter name: 訂單來源名稱
    init(name: String) {
        self.name = name
    }
}

// MARK: - NameLookupRecordProtocol

extension OrderSourceRecord: NameLookupRecordProtocol {

    /// 以訂單來源名稱比對的查詢條件
    ///
    /// - Parameter name: 要比對的訂單來源名稱
    /// - Returns: 供 `FetchDescriptor` 使用的查詢條件
    static func matchingName(_ name: String) -> Predicate<OrderSourceRecord> {
        #Predicate { $0.name == name }
    }
}
