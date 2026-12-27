//
//  PersistenceContainer.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/2.
//

import Foundation
import OSLog
import SwiftData

/// 建立 BuyLedger 的 `ModelContainer`，並記錄本機資料庫是否開得起來
enum PersistenceContainer {}

// MARK: - Nested Types

extension PersistenceContainer {

    /// 開啟磁碟上資料庫的結果
    struct Bootstrap: Sendable {

        /// 可供 SwiftData 使用的 `ModelContainer`；狀態為 `degraded` 時是空的記憶體資料庫
        let container: ModelContainer

        /// 本機資料庫開不開得起來，決定能不能匯入
        let status: Status
    }

    /// 磁碟上的資料庫開不開得起來
    enum Status: Equatable, Sendable {

        /// 本機資料庫正常開啟
        case healthy

        /// 本機資料庫無法開啟
        ///
        /// - Parameter reason: 資料庫無法開啟的原因，供 Crashlytics 記錄
        case degraded(reason: String)
    }

    /// 記憶體資料庫的使用情境
    enum InMemoryContext: Sendable {

        /// SwiftUI Preview
        case preview

        /// 單元測試與 UI 測試
        case testing

        /// 顯示在建立失敗訊息中的用途名稱
        var label: String {
            switch self {
            case .preview:
                "Preview"

            case .testing:
                "Test"
            }
        }
    }

    /// CloudKit 同步策略
    enum CloudKitOption: Equatable, Sendable {

        /// 關閉 CloudKit 同步 (純本機儲存)
        case disabled

        /// 由 SwiftData 自動從 entitlements 推斷 CloudKit container ID
        case automatic

        /// 同步到自訂 container 的 CloudKit 私有資料庫
        ///
        /// - Parameter identifier: CloudKit container 的 ID
        case privateContainer(String)

        /// 對應到 ``ModelConfiguration/CloudKitDatabase`` 的設定值
        var modelConfigurationValue: ModelConfiguration.CloudKitDatabase {
            switch self {
            case .disabled:
                return .none

            case .automatic:
                return .automatic

            case .privateContainer(let identifier):
                return .private(identifier)
            }
        }
    }
}

// MARK: - Computed Properties

extension PersistenceContainer {

    /// 正式資料庫的檔案位置；檔案不在代表裝置上沒有 SwiftData 的資料
    static var storeURL: URL {
        .applicationSupportDirectory.appending(path: "BuyLedger.store")
    }
}

// MARK: - Internal Method

extension PersistenceContainer {

    /// 建立只存在記憶體中的 `ModelContainer`
    ///
    /// - Parameter context: 使用情境，建立失敗時用來標示訊息中的用途
    /// - Returns: 沒有任何資料的記憶體資料庫容器
    /// - Note: 建立失敗代表資料庫定義有誤，會直接中止 App
    static func makeInMemory(for context: InMemoryContext) -> ModelContainer {
        do {
            return try make(storeURL: nil)
        } catch {
            // 記憶體容器建不起來代表資料庫定義有誤，沒有可退的資料庫，App 無法繼續
            fatalError(
                "Unable to create the \(context.label) in-memory container: \(error.localizedDescription)"
            )
        }
    }

    /// 開啟磁碟上的資料庫，打不開時改用暫存在記憶體的空資料庫
    ///
    /// - Parameter storeURL: 資料庫檔案的位置；檔案不存在時會建立
    /// - Returns: 開啟的結果，改用記憶體資料庫時狀態會帶著失敗原因
    /// - Note: 正式程式只在需要匯入時由 `LegacyStore` 呼叫一次，同時開兩個容器時資料會不一致
    static func makeBootstrap(storeURL: URL) -> Bootstrap {
        do {
            return Bootstrap(
                container: try make(storeURL: storeURL),
                status: .healthy
            )
        } catch {
            let reason = error.localizedDescription
            AppLogger.persistence.fault(
                "SwiftData store could not open: \(reason, privacy: .public)"
            )

            do {
                return Bootstrap(
                    container: try make(storeURL: nil),
                    status: .degraded(reason: reason)
                )
            } catch {
                let message = error.localizedDescription
                AppLogger.persistence.fault(
                    "SwiftData in-memory fallback could not open: \(message, privacy: .public)"
                )
                // 連記憶體容器都建不起來代表資料庫定義有誤，沒有可退的資料庫，App 無法繼續
                fatalError(
                    "SwiftData schema definition is invalid and cannot create an in-memory container."
                )
            }
        }
    }

#if DEBUG
    /// 建立 UI 測試可跨 App 重啟使用的本機 `ModelContainer`
    ///
    /// - Parameter storeURL: UI 測試用的資料庫檔案路徑
    /// - Returns: 存在指定路徑的本機 `ModelContainer`
    /// - Throws: 資料庫所在資料夾或資料庫建立失敗時拋出 `.containerCreationFailed(underlying:)`
    static func makePersistentForTesting(storeURL: URL) throws(PersistenceError) -> ModelContainer {
        try make(storeURL: storeURL)
    }
#endif
}

// MARK: - Private Method

private extension PersistenceContainer {

    /// 建立 `ModelContainer`，可選擇存在磁碟或記憶體
    ///
    /// - Parameter storeURL: 資料庫檔案的位置；`nil` 時只建立記憶體中的資料庫
    /// - Returns: 對應的 `ModelContainer`
    /// - Throws: 建立資料庫所在資料夾或建立 `ModelContainer` 失敗時拋出
    ///   `.containerCreationFailed(underlying:)`
    static func make(storeURL: URL?) throws(PersistenceError) -> ModelContainer {
        let schema = Schema(versionedSchema: BuyLedgerSchemaV19.self)

        let configuration: ModelConfiguration
        if let storeURL {
            try createDirectory(for: storeURL)
            configuration = ModelConfiguration(
                "BuyLedger",
                schema: schema,
                url: storeURL,
                allowsSave: true,
                cloudKitDatabase: CloudKitOption.disabled.modelConfigurationValue
            )
        } else {
            configuration = ModelConfiguration(
                "BuyLedger",
                schema: schema,
                isStoredInMemoryOnly: true,
                allowsSave: true,
                groupContainer: .none,
                cloudKitDatabase: CloudKitOption.disabled.modelConfigurationValue
            )
        }

        let container = try PersistenceError.mapContainerCreation {
            try ModelContainer(
                for: schema,
                migrationPlan: BuyLedgerMigrationPlan.self,
                configurations: configuration
            )
        }

        return container
    }

    /// 建立資料庫檔案所在的資料夾，已經存在時不變
    ///
    /// - Parameter storeURL: 資料庫檔案的位置
    /// - Throws: 建立失敗時拋出 `.containerCreationFailed(underlying:)`
    static func createDirectory(for storeURL: URL) throws(PersistenceError) {
        do {
            try FileManager.default.createDirectory(
                at: storeURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
        } catch {
            throw .containerCreationFailed(underlying: error as NSError)
        }
    }
}
