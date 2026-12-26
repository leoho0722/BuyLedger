//
//  BLUITestAISummaryConfigurationStore.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

#if DEBUG

/// 提供 UI 測試 AI 摘要金鑰的設定來源，沒有設定正式金鑰的機器也能產生摘要
struct BLUITestAISummaryConfigurationStore {}

// MARK: - AppConfigurationStoreProtocol

extension BLUITestAISummaryConfigurationStore: AppConfigurationStoreProtocol {

    /// 回傳 UI 測試使用的 API key
    ///
    /// - Parameter key: 要讀取的 Info.plist 設定名稱
    /// - Returns: 任一 AI 供應商的 API key；其他設定為 `nil`
    func string(forKey key: String) -> String? {
        let keys = AISummaryProvider.allCases.map(\.apiKeyConfigurationKey)
        guard keys.contains(key) else {
            return nil
        }
        return BLUITestStubs.stubAPIKey
    }
}

#endif
