//
//  OrdersRegularColumnScopeUITestSupport.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/11/15.
//

/// regular 訂單清單與詳情欄測試共用的略過原因
enum OrdersRegularColumnScopeUITestSupport {

    /// 版面不符時略過測試的原因與 compact 對應測試
    static let layoutScopeReason = """
    欄位歸屬只適用 regular 版面；compact 清單由 OrdersUITests 覆蓋
    compact 詳情由 OrderDetailUITests 與 OrderDetailMoreMenuUITests 覆蓋
    """
}
