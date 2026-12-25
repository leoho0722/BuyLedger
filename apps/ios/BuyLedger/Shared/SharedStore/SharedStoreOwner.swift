//
//  SharedStoreOwner.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 持有共用 Store 的 Coordinator；離開導覽路徑或呈現的 Store 都在同一次改變內關閉
@MainActor
protocol SharedStoreOwner: AnyObject {

    /// 共用 Store 的輸出，連同是哪一個 Store 送出的
    associatedtype Event: SendableMetatype

    /// 目前持有的所有共用 Store，依畫面順序
    var sharedStores: SharedStoreList<Event> { get }

    /// 處理一個輸出；畫面取走的與關閉前取走的都經過這裡
    ///
    /// - Parameter event: 要處理的輸出
    func receive(_ event: Event)
}

// MARK: - Internal Method

extension SharedStoreOwner {

    /// 改變導覽路徑或呈現項目，並收尾因此離開的 Store：取走剩下的輸出、關閉，再處理取走的輸出
    ///
    /// 所有改變都經過這裡，沒有 Store 會留著不關
    ///
    /// - Parameter change: 要做的改變
    func update(_ change: () -> Void) {
        let previous = sharedStores
        change()
        previous.finishRemoved(comparedTo: sharedStores) { event in
            receive(event)
        }
    }
}
