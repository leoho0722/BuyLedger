//
//  SharedNamespaces.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

import BuyLedgerSharedCapabilities
import BuyLedgerSharedCoreModel
import BuyLedgerSharedData
import BuyLedgerSharedMigration
import BuyLedgerSharedPresentation

/// 平台能力介面模組的命名空間
typealias SharedCapabilities = ExportedKotlinPackages.com.leoho.buyledger.shared.capabilities

/// 共用領域型別模組的命名空間
typealias SharedCoreModel = ExportedKotlinPackages.com.leoho.buyledger.shared.coremodel

/// 共用資料庫模組的命名空間
typealias SharedData = ExportedKotlinPackages.com.leoho.buyledger.shared.data

/// 從 SwiftData 遷移到共用資料庫的模組的命名空間
typealias SharedMigration = ExportedKotlinPackages.com.leoho.buyledger.shared.migration

/// 共用畫面邏輯模組的命名空間
typealias SharedPresentation = ExportedKotlinPackages.com.leoho.buyledger.shared.presentation

#if DEBUG

import BuyLedgerSharedInteropProbe

/// 驗證 Swift Export 行為的模組的命名空間，只給測試使用
typealias SharedInteropProbe = ExportedKotlinPackages.com.leoho.buyledger.shared.interopprobe

#endif
