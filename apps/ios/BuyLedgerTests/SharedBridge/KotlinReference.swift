//
//  KotlinReference.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

/// 讓 Kotlin 物件可以跨 `Task` 與 actor 使用的包裝
///
/// - Note: Swift Export 產生的類別不是 `Sendable`，只包裝設計成可以在任何執行緒使用的 Kotlin 物件；
///   `object` 要維持計算屬性，改成儲存屬性時，以屬性持有這個包裝的 `@MainActor` 型別無法呼叫 `async` 函式
struct KotlinReference<Object>: @unchecked Sendable {

    /// 被包裝的物件
    private let storage: Object

    /// 被包裝的物件
    var object: Object { storage }

    /// 包裝一個 Kotlin 物件
    ///
    /// - Parameter object: 要跨併發邊界使用的物件
    init(_ object: Object) {
        storage = object
    }
}
