//
//  MockLookupManagementStoreFactory.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

@testable import BuyLedger

/// 主檔管理頁 Store 工廠的替身，另外記下主檔種類，handle 顯示固定內容
@MainActor
final class MockLookupManagementStoreFactory: MockStoreFactory<
    LookupManagementViewState,
    any SharedPresentation.lookups.management.LookupManagementIntent,
    Never
> {

    // MARK: - Properties

    /// 各 handle 的主檔種類，順序和 `handles` 相同
    private(set) var kinds: [LookupManagedKind] = []
}

// MARK: - Computed Properties

extension MockLookupManagementStoreFactory {

    /// 以這個替身建立 handle 的工廠
    var factory: LookupManagementStoreFactory {
        LookupManagementStoreFactory(make: { kind in
            MainActor.assumeIsolated {
                self.makeHandle(kind)
            }
        })
    }
}

// MARK: - Internal Method

extension MockLookupManagementStoreFactory {

    /// 建立一個顯示固定內容的 handle
    ///
    /// - Parameter kind: 管理頁的主檔種類
    /// - Returns: 新的 handle
    func makeHandle(_ kind: LookupManagedKind) -> Handle {
        kinds.append(kind)
        return makeHandle(showing: .sample)
    }
}
