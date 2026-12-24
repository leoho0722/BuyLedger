//
//  Effect+SharedStore.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import ComposableArchitecture

// MARK: - Internal Method

extension Effect where Action: SendableMetatype {

    /// 收尾父層這次更新移除的共用 Store
    ///
    /// state 寫回後在 main actor 逐一取完輸出、關閉 Store，再依序送出要補送給父層的事件；
    /// 在那之前先停止畫面取走輸出，否則輸出會送給已經移除的元素
    ///
    /// - Parameter entries: 這次更新移除的項目
    /// - Returns: 執行收尾的 Effect；沒有項目時為 `.none`
    static func finishSharedStores(_ entries: [SharedStoreEntry<Action>]) -> Self {
        guard !entries.isEmpty else {
            return .none
        }
        MainActor.assumeIsolated {
            for entry in entries {
                entry.detach()
            }
        }
        return .run { @MainActor send in
            for entry in entries {
                for action in entry.finish() {
                    send(action)
                }
            }
        }
    }
}
