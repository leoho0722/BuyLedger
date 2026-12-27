//
//  LaunchExplanation.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// 不能顯示主內容時要說明的事；共用模組只保管它的文字，不解讀內容
struct LaunchExplanation: Codable, Hashable, Sendable {

    // MARK: - Properties

    /// 阻擋畫面的內容；SwiftData 是主要來源卻打不開，只能復原它時為 `nil`
    let block: LaunchBlock?

    /// 上一次復原 SwiftData 失敗的原因，沒有失敗過或已經改選其他動作時為 `nil`
    var recoveryFailureReason: String?
}

// MARK: - Init

extension LaunchExplanation {

    /// 由共用模組保管的文字還原
    ///
    /// - Parameter text: `text` 產生的文字；不是時結果是 `nil`
    init?(text: String) {
        let data = Data(text.utf8)
        guard let explanation = try? JSONDecoder().decode(Self.self, from: data) else { // 原因是內容不符
            return nil
        }
        self = explanation
    }
}

// MARK: - Computed Properties

extension LaunchExplanation {

    /// 交給共用模組保管的文字，內容相同時文字也相同
    var text: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        guard let data = try? encoder.encode(self) else { // 只有字串、整數與布林值，不會失敗
            return ""
        }
        return String(decoding: data, as: UTF8.self)
    }

    /// 使用者可以選的動作；共用模組以 `rawValue` 當作代碼
    var resolutions: [LaunchResolution] {
        block?.resolutions ?? [.recoverLegacyStore]
    }

    /// 上一次選的動作是否沒有做完
    var hasFailedResolution: Bool {
        recoveryFailureReason != nil || block?.hasFailedResolution == true
    }

    /// 是否可以打開資料遷移狀態頁
    var offersMigrationStatus: Bool {
        block?.reason.offersMigrationStatus ?? false
    }

    /// 啟用 App 鎖定時，是否要先解鎖才看得到內容；復原畫面會顯示資料截止的日期
    var hidesContentWhileLocked: Bool {
        block?.reason == .legacyStoreRetired
    }
}

// MARK: - Internal Method

extension LaunchExplanation {

    /// 啟用 App 鎖定時，執行這個動作之前是否要先解鎖
    ///
    /// SwiftData 打不開時，復原它不會顯示或移走讀得到的內容，不必解鎖
    ///
    /// - Parameter resolution: `resolutions` 列出的動作
    /// - Returns: 是否要先解鎖
    func needsUnlock(for resolution: LaunchResolution) -> Bool {
        block != nil && resolution.needsUnlock
    }
}
