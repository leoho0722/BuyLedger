//
//  LegacyLedgerExporter.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedMigration
import Foundation
import OSLog
import SwiftData

/// 讀出 SwiftData 的帳本，交給共用模組匯入；只讀取，不改動 SwiftData
struct LegacyLedgerExporter: Sendable {

    // MARK: - Properties

    /// 要讀出的帳本
    let database: any BuyLedgerDatabaseProtocol

    /// 匯入期間的存檔經過它，才能留到匯入完成後重做
    let coordinator: LedgerWriteCoordinator

    /// 產生商品項目的識別值與照片暫存檔的檔名
    let makeUUID: @Sendable () -> UUID

    /// 匯入完成時記下的 App 版本
    let appVersion: String
}

// MARK: - Nested Types

private extension LegacyLedgerExporter {

    /// 共用模組已經結束匯入，之後的步驟都不用做
    struct ImportEnded: Error {

        /// 匯入的結果
        let outcome: LegacyImportOutcome
    }

    /// 到目前為止讀出的內容
    struct ExportedContent {

        /// 讀出的每一種紀錄的筆數
        var recordCounts: [DatasetEntity: Int] = [:]

        /// 掃描到的問題
        var findings: [LegacyLedgerFinding] = []

        /// 讀出的內容包含到哪一筆寫入，還沒讀出時為 `nil`
        var baseline: Int64?
    }
}

// MARK: - Internal Method

extension LegacyLedgerExporter {

    /// 匯入一次；完成後之後的寫入都會在共用資料庫重做，沒有完成時只寫 SwiftData
    ///
    /// - Parameter session: 還沒開始的匯入
    /// - Returns: 匯入的結果，任何失敗都寫在結果裡
    func run(
        with session: KotlinReference<SharedMigration.LegacyImportSession>
    ) async -> LegacyImportResult {
        // 匯入會清空共用資料庫再寫入，不可以同時有寫入在重做
        await coordinator.stop()
        var content = ExportedContent()
        let outcome: LegacyImportOutcome
        do {
            outcome = try await exportLedger(to: session, content: &content)
        } catch let ended as ImportEnded {
            outcome = ended.outcome
        } catch {
            AppLogger.persistence.error("帳本沒有全部讀出，中止匯入：\(String(describing: error))")
            outcome = await abort(session)
        }

        if outcome == .completed, let baseline = content.baseline {
            await coordinator.resume(settlingThrough: baseline)
        } else {
            await coordinator.stop()
        }
        return LegacyImportResult(
            outcome: outcome,
            recordCounts: content.recordCounts,
            findings: content.findings
        )
    }
}

// MARK: - Private Method

private extension LegacyLedgerExporter {

    /// 依序交付整個帳本
    ///
    /// - Parameters:
    ///   - session: 還沒開始的匯入
    ///   - content: 記下讀出的筆數與掃描到的問題
    /// - Returns: 匯入的結果
    /// - Throws: 匯入提早結束時丟出 `ImportEnded`，讀取或寫暫存檔失敗時丟出原本的錯誤
    func exportLedger(
        to session: KotlinReference<SharedMigration.LegacyImportSession>,
        content: inout ExportedContent
    ) async throws(any Error) -> LegacyImportOutcome {
        try check(await session.object.begin())
        // 之後才寫進 SwiftData 的改動不在這次匯入內，留到匯入完成後重做
        let captured = try await coordinator.takeSnapshot { [database] in
            try await database.read { context throws(PersistenceError) in
                try LegacyLedgerSnapshot(context: context).sortedByKey()
            }
        }
        content.baseline = captured.baseline
        var snapshot = captured.content
        content.recordCounts = snapshot.recordCounts
        content.findings = LegacyLedgerScanner(snapshot: snapshot).findings()

        let converter = LegacyRecordConverter()
        let findings = content.findings.map { converter.convert($0) }
        try check(await session.object.addFindings(findings: findings))
        guard !content.findings.contains(where: \.code.abortsImport) else {
            return LegacyImportOutcome(try await session.object.abort(reason: .ANOMALIES))
        }

        try await appendRecords(of: snapshot, using: converter, to: session)
        for index in snapshot.orders.indices {
            snapshot.orders[index].photoHashes = try await appendPhotos(
                orderID: snapshot.orders[index].id,
                to: session
            )
        }
        let source = converter.convert(LedgerDatasetChecksum(snapshot: snapshot).report())
        return LegacyImportOutcome(
            try await session.object.finish(source: source, appVersion: appVersion)
        )
    }

    /// 交付照片以外的內容
    ///
    /// - Parameters:
    ///   - snapshot: 讀出的帳本
    ///   - converter: 轉換紀錄的方式
    ///   - session: 進行中的匯入
    /// - Throws: 匯入提早結束時丟出 `ImportEnded`
    func appendRecords(
        of snapshot: LegacyLedgerSnapshot,
        using converter: LegacyRecordConverter,
        to session: KotlinReference<SharedMigration.LegacyImportSession>
    ) async throws(any Error) {
        try check(
            await session.object.appendReferenceData(
                categories: snapshot.categories,
                paymentMethods: snapshot.paymentMethods.map { converter.convert($0) },
                orderSources: snapshot.orderSources.map { converter.convert($0) },
                reconciliationStatuses: snapshot.reconciliationStatuses
            )
        )
        let feeItems = snapshot.feeItems.map { converter.convert($0) }
        try check(await session.object.appendFeeItems(feeItems: feeItems))
        let campaigns = snapshot.campaigns.map { converter.convert($0) }
        try check(await session.object.appendCampaigns(campaigns: campaigns))
        let reminderLinks = snapshot.reminderLinks.map { converter.convert($0) }
        try check(await session.object.appendReminderLinks(links: reminderLinks))
        let orders = try snapshot.orders.map { order in
            try converter.convert(order) { _ in makeUUID() }
        }
        try check(await session.object.appendOrders(orders: orders))
    }

    /// 讀出一筆訂單的照片，逐張寫成暫存檔後交付
    ///
    /// - Parameters:
    ///   - orderID: 訂單編號
    ///   - session: 進行中的匯入
    /// - Returns: 每張照片的 SHA-256；讀出快照之後才刪除的訂單沒有照片
    /// - Throws: 匯入提早結束時丟出 `ImportEnded`，讀取或寫暫存檔失敗時丟出原本的錯誤
    func appendPhotos(
        orderID: String,
        to session: KotlinReference<SharedMigration.LegacyImportSession>
    ) async throws(any Error) -> [String] {
        let photos = try await database.read { context throws(PersistenceError) -> [Data] in
            var descriptor = FetchDescriptor<OrderRecord>(
                predicate: #Predicate { $0.id == orderID }
            )
            descriptor.fetchLimit = 1
            let records = try PersistenceError.mapFetch {
                try context.fetch(descriptor)
            }
            return records.first?.photos ?? []
        }

        let stagingDirectory = URL(filePath: session.object.photoStagingDirectory)
        var hashes: [String] = []
        for (position, photo) in photos.enumerated() {
            let stagingURL = stagingDirectory.appending(path: makeUUID().uuidString)
            try photo.write(to: stagingURL)
            try check(
                await session.object.appendPhoto(
                    orderId: orderID,
                    position: Int32(position),
                    stagingPath: stagingURL.path
                )
            )
            hashes.append(photo.sha256)
        }
        return hashes
    }

    /// 因為沒有讀出全部的資料而中止匯入
    ///
    /// - Parameter session: 進行中的匯入
    /// - Returns: 匯入的結果
    func abort(
        _ session: KotlinReference<SharedMigration.LegacyImportSession>
    ) async -> LegacyImportOutcome {
        do {
            return LegacyImportOutcome(try await session.object.abort(reason: .EXPORT))
        } catch {
            // 只有所在的工作被取消時才會到這裡，共用模組沒有記下這次失敗
            return .exportFailed
        }
    }

    /// 確認共用模組還可以繼續匯入
    ///
    /// - Parameter outcome: 一個步驟的回傳值，可以繼續時為 `nil`
    /// - Throws: 匯入已經結束時丟出 `ImportEnded`
    func check(_ outcome: SharedMigration.ImportOutcome?) throws(ImportEnded) {
        if let outcome {
            throw ImportEnded(outcome: LegacyImportOutcome(outcome))
        }
    }
}
