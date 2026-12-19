//
//  BLUITestHarness.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/7/24.
//

import Dependencies
import Foundation
import SwiftData
import UIKit

#if DEBUG

/// UI 測試模式的啟動 harness
///
/// - Note: 必須早於第一次解析 `@Dependency`
@MainActor
enum BLUITestHarness {

    // MARK: - Properties

    /// UI 測試模式使用的 container；正式執行為 `nil`
    private(set) static var modelContainer: ModelContainer?
}

// MARK: - Internal Method

@MainActor
extension BLUITestHarness {

    /// 帶 UI 測試啟動參數時完成全部前置注入，否則直接返回不影響正式路徑
    ///
    /// - Note: UI 測試模式預設關閉 UIView 動畫，帶 `-BLUITestKeepViewAnimations` 時保留
    static func prepareIfNeeded() {
        let configuration = BLUITestConfiguration.current

        guard configuration.isEnabled else {
            return
        }

        applyViewAnimationPolicy(for: configuration) {
            UIView.setAnimationsEnabled($0)
        }

        let container: ModelContainer
        let storeLocation: BuyLedgerDatabase.StoreLocation
        let shouldSeed: Bool

        switch configuration.persistenceMode {
        case .inMemory:
            resetPersistedState()
            container = PersistenceContainer.makeInMemory(for: .testing)
            storeLocation = .inMemory
            shouldSeed = true

        case .persistent:
            let storeURL = preparePersistentStoreURL(for: configuration)
            storeLocation = .directory(storeURL.deletingLastPathComponent())
            let hasExistingStore = FileManager.default.fileExists(atPath: storeURL.path)

            if configuration.shouldResetPersistentStore {
                resetPersistedState()
                removePersistentStore(at: storeURL)
            }

            do {
                container = try PersistenceContainer.makePersistentForTesting(storeURL: storeURL)
            } catch {
                // UI 測試環境建不起來就無法進行測試，直接中止讓失敗立即浮現
                fatalError(
                    "Unable to create the persistent UI test container: \(error.localizedDescription)"
                )
            }

            shouldSeed = configuration.shouldResetPersistentStore || !hasExistingStore
        }

        if shouldSeed {
            let context = ModelContext(container)
            let seedData = BLUITestSeedData(context: context)
            seedData.seed(configuration.seedProfile, referenceDate: configuration.referenceDate)

            do {
                try context.save()
            } catch {
                // 種子寫入失敗時 UI 測試的前提不成立，直接中止讓錯誤立即浮現
                fatalError("[BuyLedger][UITest] 種子資料寫入失敗：\(error)")
            }
        }

        modelContainer = container

        prepareDependencies {
            $0.applyUITestOverrides(
                configuration,
                container: container,
                storeLocation: storeLocation
            )
        }
    }

    /// 測試模式且未要求保留動畫時關閉一次 UIView 動畫，其餘情況不碰動畫開關
    ///
    /// - Parameters:
    ///   - configuration: UI 測試啟動設定
    ///   - setAnimationsEnabled: 設定動畫開關的函式，正式路徑傳入 `UIView.setAnimationsEnabled`
    /// - Note: 介面變化後 XCTest 的閒置等待可能一直逾時，關閉動畫可避免
    /// - Note: 保留參數供驗證呈現競態的測試使用，這類競態只發生在動畫期間
    /// - Note: 升級 Xcode 或 iPad 模擬器執行環境時重新確認是否仍需關閉：暫時拿掉本方法的呼叫，
    ///   跑一次 iPad 完整 UI 回歸，`App animations complete notification not received`
    ///   為 0 次且全部通過才可移除
    static func applyViewAnimationPolicy(
        for configuration: BLUITestConfiguration,
        setAnimationsEnabled: (Bool) -> Void
    ) {
        guard configuration.isEnabled, !configuration.shouldKeepViewAnimations else {
            return
        }
        setAnimationsEnabled(false)
    }
}

// MARK: - Private Method

@MainActor
private extension BLUITestHarness {

    /// 清除 App 的 `UserDefaults` 測試資料
    static func resetPersistedState() {
        if let domain = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: domain)
        } else {
            print("[BuyLedger][UITest] 取不到 bundle identifier，跳過設定重置")
        }
    }

    /// 取得 UI 測試使用的穩定 store 路徑，必要時建立資料夾
    ///
    /// - Parameter configuration: UI 測試啟動設定
    /// - Returns: 依種子 profile 分隔的 persistent store 路徑
    static func preparePersistentStoreURL(for configuration: BLUITestConfiguration) -> URL {
        let applicationSupport = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        )[0]
        let directory = applicationSupport.appendingPathComponent(
            "BuyLedgerUITest",
            isDirectory: true
        )

        do {
            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )
        } catch {
            // UI 測試環境建不起來就無法進行測試，直接中止讓失敗立即浮現
            fatalError(
                "Unable to create the persistent UI test directory: \(error.localizedDescription)"
            )
        }

        return directory.appendingPathComponent("\(configuration.seedProfile.rawValue).store")
    }

    /// 清除指定 persistent store 及 SQLite sidecar 檔案
    ///
    /// - Parameter storeURL: 要清除的 store 路徑
    static func removePersistentStore(at storeURL: URL) {
        let candidates = [
            storeURL,
            storeURL.appendingPathExtension("shm"),
            storeURL.appendingPathExtension("wal"),
        ]

        for candidate in candidates where FileManager.default.fileExists(atPath: candidate.path) {
            do {
                try FileManager.default.removeItem(at: candidate)
            } catch {
                // UI 測試環境建不起來就無法進行測試，直接中止讓失敗立即浮現
                fatalError(
                    "Unable to reset the persistent UI test store: \(error.localizedDescription)"
                )
            }
        }
    }
}

#endif
