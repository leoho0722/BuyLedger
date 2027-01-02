//
//  ResidueProbeModels.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/26.
//

import SwiftData

@testable import BuyLedger

/// 交易隔離測試用的探測模型
enum ResidueProbeModels {

}

// MARK: - Nested Types

extension ResidueProbeModels {

    /// 子項數量受限制的 parent
    @Model
    final class ResidueProbeParent {

        /// parent 名稱
        var name: String

        /// 最多可關聯兩個子項的關係
        @Relationship(
            deleteRule: .nullify,
            maximumModelCount: 2,
            inverse: \ResidueProbeChild.parent
        )
        var children: [ResidueProbeChild] = []

        /// 建立 parent
        ///
        /// - Parameter name: parent 名稱
        init(name: String) {
            self.name = name
        }
    }

    /// 可關聯至受限 parent 的子項
    @Model
    final class ResidueProbeChild {

        /// 子項名稱
        var name: String

        /// 所屬 parent
        var parent: ResidueProbeParent?

        /// 建立子項
        ///
        /// - Parameter name: 子項名稱
        init(name: String) {
            self.name = name
        }
    }
}
