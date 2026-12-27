//
//  LegacyStoreRetirement.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// SwiftData 退役的紀錄：不再寫入它，之後也不自動匯入；狀態檔與共用資料庫各記一份，互為備援
struct LegacyStoreRetirement: Equatable, Sendable {

    // MARK: - Properties

    /// 停止寫回 SwiftData 的時間
    let writeBackStoppedAt: EpochMilliseconds

    /// 退役的時間
    let retiredAt: EpochMilliseconds

    /// SwiftData 的資料截至什麼時候；早於停止寫回的時間時，之後的資料可能不在裡面
    let dataThrough: EpochMilliseconds
}

// MARK: - Init

extension LegacyStoreRetirement {

    /// 停止寫回的同時退役；寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameters:
    ///   - stoppedAt: 停止寫回的時間
    ///   - dataThrough: SwiftData 的資料截至什麼時候，晚於停止寫回的時間時改用停止寫回的時間
    init(stoppedAt: EpochMilliseconds, dataThrough: EpochMilliseconds) {
        self.init(
            writeBackStoppedAt: stoppedAt,
            retiredAt: stoppedAt,
            dataThrough: min(dataThrough, stoppedAt)
        )
    }
}

// MARK: - Computed Properties

extension LegacyStoreRetirement {

    /// SwiftData 可能少了停止寫回之前的最後幾筆
    var isLegacyStoreBehind: Bool {
        dataThrough < writeBackStoppedAt
    }
}

// MARK: - Internal Method

extension LegacyStoreRetirement {

    /// 判斷退役是否仍然有效；之後又改回以 SwiftData 為主時，SwiftData 有較新的資料，不算退役
    ///
    /// - Parameter landedAt: 最近一次改回以 SwiftData 為主的時間，沒有改回過時為 `nil`
    /// - Returns: 退役比改回晚，或沒有改回過時為 `true`
    func isValid(landedAt: EpochMilliseconds?) -> Bool {
        landedAt.map { retiredAt > $0 } ?? true
    }
}
