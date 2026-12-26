//
//  SharedViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 由共用 Store 的狀態對映成的畫面值
protocol SharedViewState: Equatable, SendableMetatype {

    /// 可以聚焦的輸入欄；沒有輸入欄的畫面不用宣告
    associatedtype FocusedField: Hashable = Never

    /// 狀態改變之後應該聚焦的輸入欄
    ///
    /// 有輸入欄的畫面要自己實作：聚焦的欄位消失，或畫面開啟選擇器時回傳 `nil`
    ///
    /// - Parameters:
    ///   - previous: 改變之前的畫面值
    ///   - current: 目前聚焦的輸入欄
    /// - Returns: 應該聚焦的輸入欄，`nil` 時收起鍵盤
    func resolvedFocus(from previous: Self, current: FocusedField?) -> FocusedField?
}

// MARK: - Default Implementation

extension SharedViewState where FocusedField == Never {

    /// 沒有輸入欄，焦點永遠是 `nil`
    ///
    /// - Parameters:
    ///   - previous: 改變之前的畫面值
    ///   - current: 目前聚焦的輸入欄
    /// - Returns: `nil`
    func resolvedFocus(from previous: Self, current: Never?) -> Never? {
        nil
    }
}
