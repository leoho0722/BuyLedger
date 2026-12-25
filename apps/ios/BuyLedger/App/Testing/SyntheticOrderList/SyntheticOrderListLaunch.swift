//
//  SyntheticOrderListLaunch.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared

#if DEBUG

/// 依啟動參數建立取代主內容的合成訂單清單
@MainActor
struct SyntheticOrderListLaunch {

    // MARK: - Properties

    /// 清單的筆數；輸入的行為和筆數無關，用較少的筆數縮短未最佳化建置的等待
    private let rowCount: Int32 = 240

    /// 啟動參數解析出的設定
    let configuration: BLUITestConfiguration
}

// MARK: - Internal Method

extension SyntheticOrderListLaunch {

    /// 建立合成訂單清單的 Store
    ///
    /// - Parameter environment: App 使用的共用物件
    /// - Returns: 新的 handle；啟動參數沒有要求時為 `nil`
    func makeHandle(environment: SharedEnvironment) -> SyntheticOrderListHandle? {
        guard configuration.isEnabled, configuration.shouldShowSyntheticOrderList else {
            return nil
        }
        let mapping = SyntheticOrderListMapping(reader: SharedFieldReader(screenName: "測試清單"))
        return SyntheticOrderListHandle(
            source: SharedStoreSource(
                facade: makeSyntheticOrderListStore(environment: environment, rowCount: rowCount),
                makeViewState: { mapping.makeViewState(from: $0) }
            )
        )
    }
}

#endif
