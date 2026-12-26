//
//  BLUITestHarness.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/7/24.
//

import BuyLedgerShared
import Dependencies
import Foundation
import SwiftData
import UIKit

#if DEBUG

/// UI 測試模式的啟動 harness
///
/// - Note: 必須早於第一次解析 `@Dependency`
@MainActor
enum BLUITestHarness {}

// MARK: - Internal Method

@MainActor
extension BLUITestHarness {

    /// 帶 UI 測試啟動參數時清除上一次啟動的資料，並準備設定、時間與外部服務，否則不影響正式路徑
    ///
    /// - Note: 要在建立共用容器之前呼叫：容器建立時就會讀取偏好，並取用這裡替換的依賴
    /// - Note: UI 測試模式預設關閉 UIView 動畫，帶 `-BLUITestKeepViewAnimations` 時保留
    static func prepareEnvironmentIfNeeded() {
        let configuration = BLUITestConfiguration.current

        guard configuration.isEnabled else {
            return
        }

        applyViewAnimationPolicy(for: configuration) {
            UIView.setAnimationsEnabled($0)
        }
        resetStoredData(for: configuration)

        prepareDependencies {
            $0.applyUITestOverrides(configuration)
        }
        @Dependency(\.settingsService) var settingsService
        settingsService.save(configuration.initialSettings)
    }

    /// 帶 UI 測試啟動參數時建立並注入測試的資料庫，否則不影響正式路徑
    ///
    /// - Returns: 已經放好測試資料的容器；不是 UI 測試時為 `nil`
    /// - Note: 要在 `prepareEnvironmentIfNeeded()` 之後呼叫，需要重設的檔案那時已經刪除
    static func prepareDatabaseIfNeeded() -> ModelContainer? {
        let configuration = BLUITestConfiguration.current

        guard configuration.isEnabled else {
            return nil
        }

        let container: ModelContainer
        let storeLocation: BuyLedgerDatabase.StoreLocation
        let shouldSeed: Bool

        switch configuration.persistenceMode {
        case .inMemory:
            container = PersistenceContainer.makeInMemory(for: .testing)
            storeLocation = .inMemory
            shouldSeed = true

        case .persistent:
            let storeURL = configuration.persistentStoreURL
            storeLocation = .directory(storeURL.deletingLastPathComponent())
            shouldSeed = !FileManager.default.fileExists(atPath: storeURL.path)

            do {
                try FileManager.default.createDirectory(
                    at: storeURL.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                container = try PersistenceContainer.makePersistentForTesting(storeURL: storeURL)
            } catch {
                // UI 測試環境建不起來就無法進行測試，直接中止讓失敗立即浮現
                fatalError(
                    "Unable to create the persistent UI test container: \(error.localizedDescription)"
                )
            }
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

        prepareDependencies {
            $0.buyLedgerDatabase = BuyLedgerDatabase(
                modelContainer: container,
                storeLocation: storeLocation
            )
        }
        return container
    }

    /// 帶 UI 測試啟動參數時，在正式的資料庫 Service 與共用 Store 的查詢套上測試要求的失敗
    ///
    /// - Parameter environment: App 的共用物件
    /// - Note: 要在注入 `sharedEnvironment` 與 `ledgerMirroring` 之後呼叫，缺少任何一個時無法建立正式的 Service；
    ///   也要在建立任何 Store 之前，查詢建立之後不再改變讀取的方式
    static func prepareLedgerServicesIfNeeded(environment: SharedEnvironment) {
        let configuration = BLUITestConfiguration.current

        guard configuration.isEnabled else {
            return
        }

        prepareDependencies {
            $0.applyUITestLedgerServices(configuration)
        }
        injectLedgerQueryFaultIfNeeded(into: environment, configuration: configuration)
        injectLedgerWriteFaultIfNeeded(into: environment, configuration: configuration)
    }

    /// 讓共用 Store 的查詢依啟動參數失敗；不是 UI 測試或沒有要求查詢失敗時，不改變讀取的方式
    ///
    /// - Parameters:
    ///   - environment: 提供查詢的共用物件
    ///   - configuration: UI 測試啟動設定
    ///   - sleep: 失敗之前等待指定的時長
    static func injectLedgerQueryFaultIfNeeded(
        into environment: SharedEnvironment,
        configuration: BLUITestConfiguration,
        sleep: @escaping BLUITestLedgerQueryFault.Sleep = { try await Task.sleep(for: $0) }
    ) {
        guard configuration.isEnabled,
              let fault = BLUITestLedgerQueryFault(configuration: configuration, sleep: sleep)
        else {
            return
        }
        injectLedgerQueryFault(environment: environment, fault: fault)
    }

    /// 讓共用 Store 的主檔與開團寫入依啟動參數失敗；不是 UI 測試或沒有要求寫入失敗時，不改變寫入的方式
    ///
    /// - Parameters:
    ///   - environment: 提供寫入操作的共用物件
    ///   - configuration: UI 測試啟動設定
    ///   - sleep: 交錯失敗時新增類別回覆之前的等待
    static func injectLedgerWriteFaultIfNeeded(
        into environment: SharedEnvironment,
        configuration: BLUITestConfiguration,
        sleep: @escaping BLUITestLedgerWriteFault.Sleep = { try await Task.sleep(for: $0) }
    ) {
        guard configuration.isEnabled,
              let fault = BLUITestLedgerWriteFault(configuration: configuration, sleep: sleep)
        else {
            return
        }
        injectLedgerWriteFault(environment: environment, fault: fault)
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

    /// 切換要中止時一律回報沒有可用空間，其他情況原樣返回
    ///
    /// - Parameters:
    ///   - readAvailableCapacity: 正式的讀取方式
    ///   - configuration: UI 測試啟動設定
    /// - Returns: 讀取指定位置可用空間的方式
    static func availableCapacityReader(
        replacing readAvailableCapacity: @escaping @Sendable (URL) -> Int64?,
        configuration: BLUITestConfiguration = .current
    ) -> @Sendable (URL) -> Int64? {
        guard configuration.isEnabled, configuration.migration == .notSwitched else {
            return readAvailableCapacity
        }
        return { _ in 0 }
    }

    /// 讓 UI 測試的主內容出現之前先匯入並比對完，非 UI 測試模式原樣返回
    ///
    /// - Parameters:
    ///   - service: 正式的遷移服務
    ///   - configuration: UI 測試啟動設定
    /// - Returns: UI 測試使用的遷移服務
    static func applyMigrationPolicy(
        to service: MigrationService,
        configuration: BLUITestConfiguration = .current
    ) -> MigrationService {
        guard configuration.isEnabled else {
            return service
        }

        var policyService = service
        policyService.prepare = {
            gatesAfterMigration(of: service)
        }
        return policyService
    }

    /// 清除指定的資料庫檔案，以及 SQLite 放在旁邊的 `-shm` 與 `-wal`
    ///
    /// - Parameter storeURL: 要清除的 store 路徑
    static func removePersistentStore(at storeURL: URL) {
        let paths = ["", "-shm", "-wal"].map { storeURL.path + $0 }

        for path in paths where FileManager.default.fileExists(atPath: path) {
            do {
                try FileManager.default.removeItem(atPath: path)
            } catch {
                // UI 測試環境建不起來就無法進行測試，直接中止讓失敗立即浮現
                fatalError(
                    "Unable to reset the persistent UI test store: \(error.localizedDescription)"
                )
            }
        }
    }
}

// MARK: - Private Method

@MainActor
private extension BLUITestHarness {

    /// 取得關卡的串流，主內容可以出現之前先匯入並比對完
    ///
    /// - Parameter service: 正式的遷移服務
    /// - Returns: 關卡的串流
    nonisolated static func gatesAfterMigration(
        of service: MigrationService
    ) -> AsyncStream<MigrationStatus.LaunchGate> {
        let gates = service.prepare()
        return AsyncStream { continuation in
            let forwarding = Task {
                for await gate in gates {
                    if gate == .ready {
                        service.send(.importLegacyStore)
                        // 先比對過，主內容出現之後就不會再比對，狀態頁的內容才固定
                        service.send(.compareStoresDaily)
                        await service.waitUntilIdle()
                    }
                    continuation.yield(gate)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in
                forwarding.cancel()
            }
        }
    }

    /// 清除上一次啟動留下的設定、資料庫與遷移檔案，要保留的資料不清除
    ///
    /// - Parameter configuration: UI 測試啟動設定
    static func resetStoredData(for configuration: BLUITestConfiguration) {
        var shouldRemoveMigrationFiles = configuration.shouldRemoveMigrationFiles

        switch configuration.persistenceMode {
        case .inMemory:
            resetPersistedState()

        case .persistent:
            let storeURL = configuration.persistentStoreURL
            if configuration.shouldResetPersistentStore {
                resetPersistedState()
                removePersistentStore(at: storeURL)
            }
            if !FileManager.default.fileExists(atPath: storeURL.path) {
                // 資料庫重新建立時，不可以沿用上一個資料庫切換過的共用資料庫
                shouldRemoveMigrationFiles = true
            }
        }

        if shouldRemoveMigrationFiles {
            removeMigrationFiles(at: configuration.migrationFileLocations)
        }
    }

    /// 清除 App 的 `UserDefaults` 測試資料
    static func resetPersistedState() {
        if let domain = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: domain)
        } else {
            print("[BuyLedger][UITest] 取不到 bundle identifier，跳過設定重置")
        }
    }

    /// 清除上一次啟動留下的遷移檔案
    ///
    /// - Parameter locations: UI 測試的遷移檔案位置
    static func removeMigrationFiles(at locations: MigrationFileLocations) {
        guard FileManager.default.fileExists(atPath: locations.rootDirectory.path) else {
            return
        }

        do {
            try FileManager.default.removeItem(at: locations.rootDirectory)
        } catch {
            // UI 測試環境建不起來就無法進行測試，直接中止讓失敗立即浮現
            fatalError("Unable to reset the UI test migration files: \(error.localizedDescription)")
        }
    }
}

#endif
