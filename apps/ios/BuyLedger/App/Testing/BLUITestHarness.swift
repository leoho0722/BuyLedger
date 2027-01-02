//
//  BLUITestHarness.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/7/24.
//

import BuyLedgerShared
import Foundation
import UIKit

#if DEBUG

import BuyLedgerSharedDebugSupport

/// UI 測試模式的啟動 harness
///
/// 系統功能與系統值由 `AppPlatform` 替換，這裡處理資料的清除與種子，以及套在正式組裝結果上的測試行為
@MainActor
struct BLUITestHarness {

    // MARK: - Properties

    /// 這次啟動的 UI 測試啟動設定
    let configuration: BLUITestConfiguration
}

// MARK: - Internal Method

@MainActor
extension BLUITestHarness {

    /// 帶 UI 測試啟動參數時清除上一次啟動的資料，並寫入測試的設定，否則不影響正式路徑
    ///
    /// - Parameter settingsService: 寫入設定的操作
    /// - Note: 要在建立共用容器之前呼叫：容器建立時就會讀取偏好，之後的步驟可能開啟資料庫
    /// - Note: UI 測試模式預設關閉 UIView 動畫，帶 `-BLUITestKeepViewAnimations` 時保留
    func prepareEnvironmentIfNeeded(settingsService: SettingsService) {
        guard configuration.isEnabled else {
            return
        }

        applyViewAnimationPolicy {
            UIView.setAnimationsEnabled($0)
        }
        resetStoredData()
        if configuration.shouldDamageSharedDatabase {
            damageSharedDatabase(at: configuration.databaseURL)
        }
        settingsService.save(configuration.settings(replacing: settingsService.load()))
    }

    /// 開啟帳本之前把種子寫進共用資料庫；空的組合不建立資料庫，和第一次安裝走相同的路徑
    ///
    /// 已經有資料庫檔案時不寫入，即使它打不開或沒有內容：上一次啟動的修改與移開帳本的結果都要保留
    ///
    /// - Parameter environment: 要放種子的共用物件
    nonisolated func seedLedgerIfNeeded(
        in environment: KotlinReference<SharedEnvironment>
    ) async {
        guard configuration.isEnabled,
              configuration.seedProfile != .empty,
              !FileManager.default.fileExists(atPath: configuration.databaseURL.path)
        else {
            return
        }

        do {
            let result = try await seedLedger(
                environment: environment.object,
                profile: configuration.seedProfile.sharedProfile
            )
            if case .failed(let failure) = result.sealedType() {
                // 種子寫入失敗時 UI 測試的前提不成立，直接中止讓錯誤立即浮現
                fatalError("[BuyLedger][UITest] 種子資料寫入失敗：\(failure.value.reason)")
            }
        } catch {
            // 只有取消會丟出錯誤，這時不會再開啟帳本
            print("[BuyLedger][UITest] 種子資料寫入中止：\(error)")
        }
    }

    /// 帶 UI 測試啟動參數時，讓共用 Store 的查詢與寫入依測試要求失敗
    ///
    /// - Parameter environment: App 的共用物件
    /// - Note: 要在建立任何 Store 之前呼叫，查詢建立之後不再改變讀取的方式
    func injectLedgerFaultsIfNeeded(into environment: SharedEnvironment) {
        injectLedgerQueryFaultIfNeeded(into: environment)
        injectLedgerWriteFaultIfNeeded(into: environment)
    }

    /// 讓共用 Store 的查詢依啟動參數失敗；不是 UI 測試或沒有要求查詢失敗時，不改變讀取的方式
    ///
    /// - Parameters:
    ///   - environment: 提供查詢的共用物件
    ///   - sleep: 失敗之前等待指定的時長
    func injectLedgerQueryFaultIfNeeded(
        into environment: SharedEnvironment,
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
    ///   - sleep: 交錯失敗時新增類別回覆之前的等待
    func injectLedgerWriteFaultIfNeeded(
        into environment: SharedEnvironment,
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
    /// - Parameter setAnimationsEnabled: 設定動畫開關的函式，正式路徑傳入 `UIView.setAnimationsEnabled`
    /// - Note: 介面變化後 XCTest 的閒置等待可能一直逾時，關閉動畫可避免
    /// - Note: 保留參數供驗證呈現競態的測試使用，這類競態只發生在動畫期間
    /// - Note: 升級 Xcode 或 iPad 模擬器執行環境時重新確認是否仍需關閉：暫時拿掉本方法的呼叫，
    ///   跑一次 iPad 完整 UI 回歸，`App animations complete notification not received`
    ///   為 0 次且全部通過才可移除
    func applyViewAnimationPolicy(setAnimationsEnabled: (Bool) -> Void) {
        guard configuration.isEnabled, !configuration.shouldKeepViewAnimations else {
            return
        }
        setAnimationsEnabled(false)
    }

    /// 不讀系統相簿，改用固定的單色圖片走完正規化與寫入暫存檔，非 UI 測試模式原樣返回
    ///
    /// - Parameters:
    ///   - service: 正式的照片操作
    ///   - writer: 正規化照片並寫進暫存目錄
    /// - Returns: 匯入照片與刪除暫存檔的操作
    func photoService(replacing service: PhotoService, writer: StagedPhotoWriter) -> PhotoService {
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
}

// MARK: - Private Method

@MainActor
private extension BLUITestHarness {

    /// 清除上一次啟動留下的設定與檔案；檔案資料庫只在要求從頭開始時清除
    func resetStoredData() {
        guard configuration.persistenceMode == .inMemory
            || configuration.shouldResetPersistentStore
        else {
            return
        }

        resetUserDefaults()
        removeItem(at: configuration.launchFileLocations.rootDirectory)
    }

    /// 清除 App 的 `UserDefaults` 測試資料
    func resetUserDefaults() {
        if let domain = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: domain)
        } else {
            print("[BuyLedger][UITest] 取不到 bundle identifier，跳過設定重置")
        }
    }

    /// 把上一次啟動留下的共用資料庫換成不是資料庫的內容，之後的開啟都會失敗；還沒有資料庫時不處理
    ///
    /// - Parameter databaseURL: 共用資料庫檔案的位置
    func damageSharedDatabase(at databaseURL: URL) {
        guard FileManager.default.fileExists(atPath: databaseURL.path) else {
            return
        }

        // 還沒寫回主檔的內容也要刪掉，否則檔案會被還原
        for suffix in ["", "-shm", "-wal"] {
            removeItem(at: URL(filePath: databaseURL.path + suffix))
        }
        do {
            try Data(repeating: 0x5A, count: 8_192).write(to: databaseURL)
        } catch {
            // UI 測試環境建不起來就無法進行測試，直接中止讓失敗立即浮現
            fatalError("Unable to damage the UI test database: \(error.localizedDescription)")
        }
    }

    /// 刪除檔案或整個目錄；不在時不處理
    ///
    /// - Parameter url: 要刪除的位置
    func removeItem(at url: URL) {
        guard FileManager.default.fileExists(atPath: url.path) else {
            return
        }

        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            // UI 測試環境建不起來就無法進行測試，直接中止讓失敗立即浮現
            fatalError("Unable to reset the UI test files: \(error.localizedDescription)")
        }
    }
}

#endif
