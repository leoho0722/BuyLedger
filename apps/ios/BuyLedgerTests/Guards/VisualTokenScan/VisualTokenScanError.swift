//
//  VisualTokenScanError.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

/// 視覺數值掃描無法得出結論的原因
enum VisualTokenScanError: Error, Equatable {

    /// 目錄內沒有 Swift 檔，附上目錄的路徑
    case noSources(String)
}
