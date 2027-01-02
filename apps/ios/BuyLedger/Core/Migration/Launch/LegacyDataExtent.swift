//
//  LegacyDataExtent.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 切換時 SwiftData 的資料截至什麼時候，決定怎麼記錄它的退役
enum LegacyDataExtent: Equatable, Sendable {

    /// 剛確認兩邊相同，資料截至切換的時間
    case upToSwitch

    /// 這次沒有比對，資料只能算到之前記下的時間
    ///
    /// - Parameter time: 資料截至的時間
    case through(EpochMilliseconds)

    /// 裝置上沒有 SwiftData，不記錄退役
    case noStore
}
