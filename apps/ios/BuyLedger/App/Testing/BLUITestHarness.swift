//
//  BLUITestHarness.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/7/24.
//

import BuyLedgerShared
import Foundation
import SwiftData
import UIKit

#if DEBUG

import BuyLedgerSharedDebugSupport

/// UI 測試模式的啟動 harness
///
/// 系統功能與系統值由 `AppPlatform` 替換，這裡處理資料的清除與種子，以及套在正式組裝結果上的測試行為
@MainActor
enum BLUITestHarness {}

// MARK: - Internal Method

@MainActor
extension BLUITestHarness {

    /// 帶 UI 測試啟動參數時清除上一次啟動的資料，並寫入測試的設定，否則不影響正式路徑
    ///
    /// - Parameters:
    ///   - settingsService: 寫入設定的操作
    ///   - configuration: UI 測試啟動設定
    /// - Note: 要在建立共用容器之前呼叫：容器建立時就會讀取偏好，之後的步驟可能開啟資料庫
    /// - Note: UI 測試模式預設關閉 UIView 動畫，帶 `-BLUITestKeepViewAnimations` 時保留
    static func prepareEnvironmentIfNeeded(
        settingsService: SettingsService,
        configuration: BLUITestConfiguration = .current
    ) {
        guard configuration.isEnabled else {
            return
        }

        applyViewAnimationPolicy(for: configuration) {
            UIView.setAnimationsEnabled($0)
        }
        resetStoredData(for: configuration)
        if configuration.shouldDamageSharedDatabase {
            damageSharedDatabase(at: configuration.migrationFileLocations)
        }
        settingsService.save(configuration.settings(replacing: settingsService.load()))
    }

    /// 帶 UI 測試啟動參數時準備測試的 SwiftData，否則不影響正式路徑
    ///
    /// - Parameter configuration: UI 測試啟動設定
    /// - Returns: 要經過資料遷移時是已經放好種子的資料庫；不經過時裝置上沒有 SwiftData，開啟它代表 App 有錯；
    ///   不是 UI 測試時為 `nil`
    /// - Note: 要在 `prepareEnvironmentIfNeeded(settingsService:configuration:)` 之後呼叫，
    ///   需要重設的檔案那時已經刪除
    static func prepareLegacyStoreIfNeeded(
        configuration: BLUITestConfiguration = .current
    ) -> LegacyStore? {
        guard configuration.isEnabled else {
            return nil
        }
        guard configuration.migration != nil else {
            return LegacyStore(source: .file(configuration.unusedLegacyStoreURL)) {
                fatalError("[BuyLedger][UITest] 種子直接寫進共用資料庫的啟動不可以開啟 SwiftData")
            }
        }

        let container: ModelContainer
        let source: LegacyStoreSource
        let storeLocation: BuyLedgerDatabase.StoreLocation
        let shouldSeed: Bool

        switch configuration.persistenceMode {
        case .inMemory:
            container = PersistenceContainer.makeInMemory(for: .testing)
            source = .inMemory
            storeLocation = .inMemory
            shouldSeed = true

        case .persistent:
            let storeURL = configuration.persistentStoreURL
            source = .file(storeURL)
            storeLocation = .directory(storeURL.deletingLastPathComponent())
            shouldSeed = !FileManager.default.fileExists(atPath: storeURL.path)

            do {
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

        let database = BuyLedgerDatabase(modelContainer: container, storeLocation: storeLocation)
        return LegacyStore(source: source) {
            LegacyStore.Opening(database: database, isAvailable: true)
        }
    }

    /// 帶 UI 測試啟動參數時，讓共用 Store 的查詢與寫入依測試要求失敗
    ///
    /// - Parameters:
    ///   - environment: App 的共用物件
    ///   - configuration: UI 測試啟動設定
    /// - Note: 要在建立任何 Store 之前呼叫，查詢建立之後不再改變讀取的方式
    static func injectLedgerFaultsIfNeeded(
        into environment: SharedEnvironment,
        configuration: BLUITestConfiguration = .current
    ) {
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

    /// 不讀系統相簿，改用固定的單色圖片走完正規化與寫入暫存檔，非 UI 測試模式原樣返回
    ///
    /// - Parameters:
    ///   - service: 正式的照片操作
    ///   - writer: 正規化照片並寫進暫存目錄
    ///   - configuration: UI 測試啟動設定
    /// - Returns: 匯入照片與刪除暫存檔的操作
    static func photoService(
        replacing service: PhotoService,
        writer: StagedPhotoWriter,
        configuration: BLUITestConfiguration = .current
    ) -> PhotoService {
        guard configuration.isEnabled else {
            return service
        }
        let cache = BLUITestPhotoCache()
        return PhotoService(
            importPhotos: { items in
                await writer.stage(Array(items.indices)) { index in
                    cache.photo(at: index)
                }
            },
            discardStagedPhotos: service.discardStagedPhotos
        )
    }

    /// 種子要直接寫進共用資料庫時，還沒有狀態檔就先記為已切換，其他情況原樣返回
    ///
    /// - Parameters:
    ///   - makeStateStore: 正式的建立方式
    ///   - now: 取得目前時間，要和共用資料庫的時鐘相同
    ///   - configuration: UI 測試啟動設定
    /// - Returns: 依狀態檔所在的目錄與目前的版本建立讀寫狀態檔的物件的方式
    static func stateStoreFactory(
        replacing makeStateStore: @escaping @Sendable (URL, String) -> MigrationStateStore,
        now: @escaping @Sendable () -> Date,
        configuration: BLUITestConfiguration = .current
    ) -> @Sendable (URL, String) -> MigrationStateStore {
        guard configuration.shouldSeedSharedDatabase else {
            return makeStateStore
        }
        return { directory, writerBuild in
            let stateStore = makeStateStore(directory, writerBuild)
            recordSwitchIfNeeded(in: stateStore, at: now())
            return stateStore
        }
    }

    /// 讓 UI 測試的主內容出現之前先放好資料，非 UI 測試模式原樣返回
    ///
    /// 沒有指定資料遷移要做到哪裡時，種子直接寫進共用資料庫，不匯入也不比對；指定時先匯入並比對完
    ///
    /// - Parameters:
    ///   - service: 正式的遷移服務
    ///   - environment: 要放種子的共用物件
    ///   - configuration: UI 測試啟動設定
    /// - Returns: UI 測試使用的遷移服務
    static func applyMigrationPolicy(
        to service: MigrationService,
        environment: KotlinReference<SharedEnvironment>,
        configuration: BLUITestConfiguration = .current
    ) -> MigrationService {
        guard configuration.isEnabled else {
            return service
        }

        var policyService = service
        if configuration.shouldSeedSharedDatabase {
            let profile = configuration.seedProfile
            policyService.prepare = {
                gatesAfterSeeding(profile, in: environment, of: service)
            }
        } else {
            policyService.prepare = {
                gatesAfterMigration(of: service)
            }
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

    /// 還沒有狀態檔時記為已切換，並記下 SwiftData 已經退役，啟動時才不會匯入，也不會留下問題紀錄
    ///
    /// - Parameters:
    ///   - stateStore: 這次啟動使用的狀態檔
    ///   - date: 記為切換的時間
    nonisolated static func recordSwitchIfNeeded(
        in stateStore: MigrationStateStore,
        at date: Date
    ) {
        guard stateStore.access == .notEstablished else {
            return
        }

        let time = EpochMilliseconds(date)
        do throws(MigrationStateError) {
            try stateStore.establish(
                from: .readable(
                    switchedAt: time,
                    landedAt: nil,
                    retirement: LegacyStoreRetirement(stoppedAt: time, dataThrough: time)
                )
            )
        } catch {
            // UI 測試環境建不起來就無法進行測試，直接中止讓失敗立即浮現
            fatalError("[BuyLedger][UITest] 寫不進遷移狀態檔：\(error)")
        }
    }

    /// 取得關卡的串流，開始準備之前先把種子寫進共用資料庫
    ///
    /// - Parameters:
    ///   - profile: 要寫入的種子組合
    ///   - environment: 要放種子的共用物件
    ///   - service: 正式的遷移服務
    /// - Returns: 關卡的串流
    nonisolated static func gatesAfterSeeding(
        _ profile: BLUITestSeedProfile,
        in environment: KotlinReference<SharedEnvironment>,
        of service: MigrationService
    ) -> AsyncStream<MigrationStatus.LaunchGate> {
        AsyncStream { continuation in
            let forwarding = Task {
                await writeSeed(profile, to: environment)
                for await gate in service.prepare() {
                    continuation.yield(gate)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in
                forwarding.cancel()
            }
        }
    }

    /// 把種子寫進共用資料庫；已經放過種子時維持原本的內容
    ///
    /// - Parameters:
    ///   - profile: 要寫入的種子組合
    ///   - environment: 要放種子的共用物件
    nonisolated static func writeSeed(
        _ profile: BLUITestSeedProfile,
        to environment: KotlinReference<SharedEnvironment>
    ) async {
        do {
            let result = try await seedLedger(
                environment: environment.object,
                profile: profile.sharedProfile
            )
            if case .failed(let failure) = result.sealedType() {
                // 種子寫入失敗時 UI 測試的前提不成立，直接中止讓錯誤立即浮現
                fatalError("[BuyLedger][UITest] 種子資料寫入失敗：\(failure.value.reason)")
            }
        } catch {
            // 只有取消會丟出錯誤，這時不再需要關卡
            print("[BuyLedger][UITest] 種子資料寫入中止：\(error)")
        }
    }

    /// 取得關卡的串流，主內容可以出現之前先做完匯入的收尾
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
                        // 主內容出現之後就不會再執行，狀態頁的內容才固定
                        service.send(.cleanUpAfterLaunch)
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
            if !configuration.shouldSeedSharedDatabase,
               !FileManager.default.fileExists(atPath: storeURL.path) {
                // SwiftData 重新建立時，不可以沿用上一個 SwiftData 切換過的共用資料庫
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

    /// 把上一次啟動留下的共用資料庫換成不是資料庫的內容，之後的開啟都會失敗；還沒有資料庫時不處理
    ///
    /// - Parameter locations: UI 測試的遷移檔案位置
    static func damageSharedDatabase(at locations: MigrationFileLocations) {
        let databaseURL = locations.sharedDatabaseDirectory.appending(path: "BuyLedger-shared.db")
        guard FileManager.default.fileExists(atPath: databaseURL.path) else {
            return
        }

        // 還沒寫回主檔的內容也要刪掉，否則檔案會被還原
        removePersistentStore(at: databaseURL)
        do {
            try Data(repeating: 0x5A, count: 8_192).write(to: databaseURL)
        } catch {
            // UI 測試環境建不起來就無法進行測試，直接中止讓失敗立即浮現
            fatalError("Unable to damage the UI test database: \(error.localizedDescription)")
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
