//
//  LookupCatalogTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/8/1.
//

import Foundation
import Testing

@testable import BuyLedger

/// `LookupCatalog` 的單元測試
struct LookupCatalogTests {

    /// 驗證訂單來源名稱清單由訂單來源設定衍生，名稱順序與設定清單相同
    @Test
    func orderSourceNames_目錄含訂單來源設定_由設定衍生名稱清單並保留順序() {
        // Given
        let catalog = LookupCatalog(
            orderSourceInfos: [
                .fixture(name: "蝦皮", fees: [FeeItemValue(feeItemName: "平台手續費", value: 5)]),
                .fixture(name: "IG"),
            ]
        )

        // When
        let orderSources = catalog.orderSourceNames

        // Then
        #expect(orderSources == ["蝦皮", "IG"])
    }
}
