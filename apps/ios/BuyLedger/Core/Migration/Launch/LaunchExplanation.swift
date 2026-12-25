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

    /// 上一次復原 SwiftData 失敗的原因，沒有失敗過或已經取消時為 `nil`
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

    /// 使用者可以選的事；復原失敗過時只能再試一次，或回到原本的阻擋畫面
    var selections: [LaunchSelection] {
        guard let block else {
            return [.resolution(.recoverLegacyStore)]
        }
        guard recoveryFailureReason == nil else {
            return [.resolution(.recoverLegacyStore), .recoveryCancellation]
        }
        return block.resolutions.map { .resolution($0) }
    }

    /// 上一次選的事是否沒有做完
    var hasFailedResolution: Bool {
        recoveryFailureReason != nil || block?.hasFailedResolution == true
    }

    /// 是否可以打開資料遷移狀態頁；只有切換沒有完成時，狀態頁有阻擋畫面沒寫的內容
    var offersMigrationStatus: Bool {
        guard case .switchAborted? = block?.reason else {
            return false
        }
        return true
    }
}
