//
//  ObservationTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Observation

@testable import BuyLedger

/// 等待 `@Observable` 物件的內容改變
enum ObservationTestSupport {

    /// 等到讀出的內容符合條件，條件裡讀到的屬性改變時重新判斷
    ///
    /// - Note: 一直不符合時不會返回，測試以時間上限判定失敗
    /// - Parameter isExpected: 判斷內容是否符合
    @MainActor
    static func wait(until isExpected: @MainActor () -> Bool) async {
        while !isExpected() {
            await withCheckedContinuation { continuation in
                withObservationTracking {
                    _ = isExpected()
                } onChange: {
                    // 在改變之前呼叫，恢復之後主執行緒已經換成新的值
                    continuation.resume()
                }
            }
        }
    }
}
