//
//  SharedLedgerTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedMigration
import Foundation

@testable import BuyLedger

/// 需要共用資料庫的測試共用的準備與收尾
enum SharedLedgerTestSupport {

}

// MARK: - Internal Method

extension SharedLedgerTestSupport {

    /// 建立空的共用資料庫後執行測試，結束時關閉並刪除
    ///
    /// - Parameter body: 使用共用物件的測試
    /// - Throws: 建立資料庫、`body` 或刪除目錄失敗時丟出錯誤
    static func withLedger(
        _ body: (KotlinReference<SharedEnvironment>) async throws -> Void
    ) async throws {
        let directory = try TemporaryLedgerDirectory()
        let environment = KotlinReference(
            makeSharedEnvironment(
                configuration: directory.configuration(clockEpochMillis: 1_700_000_000_000)
            )
        )
        // 開始匯入會建立空的資料庫，放棄後資料庫仍然開啟
        _ = try await environment.object.makeLegacyImportSession().begin()
        try await body(environment)
        try await environment.object.close()
        try directory.remove()
    }

    /// 準備好已經開始重做寫入的協調者後執行測試，共用資料庫沒有開啟
    ///
    /// - Parameters:
    ///   - direction: 雙寫的方向
    ///   - requestPhotoRepair: 收到補回照片的要求時執行的動作
    ///   - body: 使用協調者的測試，另外收到每一次重做的紀錄
    /// - Throws: 建立或刪除暫存目錄、或 `body` 失敗時丟出錯誤
    static func withMirroring(
        direction: MirrorDirection = .beforeSwitch,
        requestPhotoRepair: @escaping LedgerMirroring.RequestPhotoRepair = { _ in },
        _ body: (LedgerMirroring, MirroredWriteLog) async throws -> Void
    ) async throws {
        let directory = try TemporaryLedgerDirectory()
        let log = MirroredWriteLog()
        let mirroring = LedgerMirroring(
            coordinator: LedgerWriteCoordinator(
                stateStore: MigrationStateStoreTestSupport.makeStore(
                    in: directory.locations.rootDirectory
                )
            ),
            environment: KotlinReference(
                makeSharedEnvironment(configuration: directory.configuration())
            ),
            recordWrite: { operationName, outcome in
                log.append(MirroredWriteLog.Entry(operationName: operationName, outcome: outcome))
            },
            requestPhotoRepair: requestPhotoRepair
        )
        await mirroring.coordinator.use(direction.primaryStore)
        // 沒有序號檔時當成兩邊可能不同，要先結清才會開始重做
        let snapshot = await mirroring.coordinator.takeSnapshot {}
        await mirroring.coordinator.resume(settlingThrough: snapshot.baseline)
        try await body(mirroring, log)
        await mirroring.coordinator.waitUntilIdle()
        try await mirroring.environment.object.close()
        try directory.remove()
    }
}
