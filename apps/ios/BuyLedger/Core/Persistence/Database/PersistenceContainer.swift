//
//  PersistenceContainer.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/2.
//

import Foundation
import OSLog
import SwiftData

/// 開啟磁碟上的 SwiftData 資料庫，並記錄本機資料庫是否開得起來
struct PersistenceContainer {

    // MARK: - Properties

    /// 資料庫檔案的位置
    let storeURL: URL
}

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

    /// 只存在記憶體的 SwiftData 資料庫，供 Preview 與測試使用
    struct InMemory {

        /// 使用情境，建立失敗時用來標示訊息中的用途
        let context: InMemoryContext

        /// 建立只存在記憶體中的 `ModelContainer`
        ///
        /// - Returns: 沒有任何資料的記憶體資料庫容器
        /// - Note: 建立失敗代表資料庫定義有誤，會直接中止 App
        func makeContainer() -> ModelContainer {
            do {
                return try SchemaOpener().openInMemory()
            } catch {
                // 記憶體容器建不起來代表資料庫定義有誤，沒有可退的資料庫，App 無法繼續
                fatalError(
                    "Unable to create the \(context.label) in-memory container: \(error.localizedDescription)"
                )
            }
        }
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
}

// MARK: - Private Nested Types

private extension PersistenceContainer {

    /// 以目前的 schema 與遷移計畫開啟資料庫，磁碟與記憶體共用同一份定義
    struct SchemaOpener {

        /// 目前的 schema
        let schema = Schema(versionedSchema: BuyLedgerSchemaV19.self)

        /// 開啟磁碟上的資料庫，檔案不存在時建立
        ///
        /// - Parameter storeURL: 資料庫檔案的位置
        /// - Returns: 存在 `storeURL` 的資料庫容器
        /// - Throws: 建立失敗時拋出 `.containerCreationFailed(underlying:)`
        func open(at storeURL: URL) throws(PersistenceError) -> ModelContainer {
            try open(
                ModelConfiguration(
                    "BuyLedger",
                    schema: schema,
                    url: storeURL,
                    allowsSave: true,
                    cloudKitDatabase: .none
                )
            )
        }

        /// 建立記憶體中的資料庫
        ///
        /// - Returns: 沒有任何資料的資料庫容器
        /// - Throws: 建立失敗時拋出 `.containerCreationFailed(underlying:)`
        func openInMemory() throws(PersistenceError) -> ModelContainer {
            try open(
                ModelConfiguration(
                    "BuyLedger",
                    schema: schema,
                    isStoredInMemoryOnly: true,
                    allowsSave: true,
                    groupContainer: .none,
                    cloudKitDatabase: .none
                )
            )
        }

        /// 以指定的設定建立資料庫容器
        ///
        /// - Parameter configuration: 資料庫的位置與存取方式
        /// - Returns: 套用遷移計畫的資料庫容器
        /// - Throws: 建立失敗時拋出 `.containerCreationFailed(underlying:)`
        private func open(
            _ configuration: ModelConfiguration
        ) throws(PersistenceError) -> ModelContainer {
            try PersistenceError.mapContainerCreation {
                try ModelContainer(
                    for: schema,
                    migrationPlan: BuyLedgerMigrationPlan.self,
                    configurations: configuration
                )
            }
        }
    }
}

// MARK: - Computed Properties

extension PersistenceContainer {

    /// 正式資料庫的檔案位置；檔案不在代表裝置上沒有 SwiftData 的資料
    static var defaultStoreURL: URL {
        .applicationSupportDirectory.appending(path: "BuyLedger.store")
    }
}

// MARK: - Internal Method

extension PersistenceContainer {

    /// 開啟磁碟上的資料庫，打不開時改用暫存在記憶體的空資料庫
    ///
    /// - Returns: 開啟的結果，改用記憶體資料庫時狀態會帶著失敗原因
    /// - Note: `storeURL` 的檔案不存在時會建立；正式程式只在需要匯入時由 `LegacyStore` 呼叫一次，
    ///   同時開兩個容器時資料會不一致
    func makeBootstrap() -> Bootstrap {
        do {
            return Bootstrap(
                container: try make(),
                status: .healthy
            )
        } catch {
            let reason = error.localizedDescription
            AppLogger.persistence.fault(
                "SwiftData store could not open: \(reason, privacy: .public)"
            )

            do {
                return Bootstrap(
                    container: try SchemaOpener().openInMemory(),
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
    /// - Returns: 存在 `storeURL` 的本機 `ModelContainer`
    /// - Throws: 資料庫所在資料夾或資料庫建立失敗時拋出 `.containerCreationFailed(underlying:)`
    func makePersistentForTesting() throws(PersistenceError) -> ModelContainer {
        try make()
    }
#endif
}

// MARK: - Private Method

private extension PersistenceContainer {

    /// 建立資料夾並開啟 `storeURL` 的資料庫
    ///
    /// - Returns: 存在 `storeURL` 的 `ModelContainer`
    /// - Throws: 建立資料庫所在資料夾或建立 `ModelContainer` 失敗時拋出
    ///   `.containerCreationFailed(underlying:)`
    func make() throws(PersistenceError) -> ModelContainer {
        try createDirectory()
        return try SchemaOpener().open(at: storeURL)
    }

    /// 建立資料庫檔案所在的資料夾，已經存在時不變
    ///
    /// - Throws: 建立失敗時拋出 `.containerCreationFailed(underlying:)`
    func createDirectory() throws(PersistenceError) {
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
