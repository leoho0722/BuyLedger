//
//  SharedLedger.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import BuyLedgerSharedMigration
import Foundation
import OSLog

/// 共用資料庫的遷移操作，把共用模組的結果轉成 App 的型別
struct SharedLedger: Sendable {

    // MARK: - Properties

    /// 共用模組的物件
    let environment: KotlinReference<SharedEnvironment>
}

// MARK: - Nested Types

extension SharedLedger {

    /// 記錄一次切換後的比對之後的狀態
    struct RecordedComparison: Equatable, Sendable {

        /// 進行中的對齊使用的冷備份目錄名，沒有進行中的對齊時為 `nil`
        let backupName: String?
    }
}

// MARK: - Internal Method

extension SharedLedger {

    /// 開啟既有的共用資料庫並讀取遷移狀態，檔案不在時不會建立
    ///
    /// - Returns: 開啟與讀取的結果
    func open() async -> SharedLedgerAccess {
        do {
            let result = try await environment.object.migrationLedger().`open`()
            switch result.sealedType() {
            case .opened:
                return await status().map { .readable($0) } ?? .unreadable

            case .missing:
                return .missing

            case .newerSchema(let result):
                AppLogger.persistence.error(
                    "共用資料庫由較新的版本寫入：\(result.value.version, privacy: .public)"
                )
                return .newerSchema

            case .unreadable(let result):
                AppLogger.persistence.error(
                    "共用資料庫打不開：\(result.value.diagnosticCode, privacy: .public)"
                )
                return .unopenable
            }
        } catch {
            logFailure(of: "開啟共用資料庫", error)
            return .unopenable
        }
    }

    /// 讀取遷移狀態，不會開啟資料庫
    ///
    /// - Returns: 遷移狀態，資料庫沒有開啟或讀取失敗時為 `nil`
    func status() async -> SharedLedgerStatus? {
        do {
            return try await environment.object.migrationLedger().status()
                .map { SharedLedgerStatus($0) }
        } catch {
            logFailure(of: "讀取遷移狀態", error)
            return nil
        }
    }

    /// 檢查資料庫檔案的內容有沒有毀損，不會開啟資料庫
    ///
    /// - Returns: 沒有毀損時為 `true`；沒有開啟或檢查失敗時為 `false`
    func isIntact() async -> Bool {
        do {
            let result = try await environment.object.ledgerInspector().quickCheck()
            if result != .PASSED {
                AppLogger.persistence.error(
                    "共用資料庫沒有通過檢查：\(result.description, privacy: .public)"
                )
            }
            return result == .PASSED
        } catch {
            logFailure(of: "檢查共用資料庫", error)
            return false
        }
    }

    /// 把整個共用資料庫的目錄改名，並在原本的位置建立空的資料庫；中斷後以同一個名稱再呼叫會接著做
    ///
    /// - Parameter directoryName: 移開後的目錄名，要先記在狀態檔
    /// - Returns: 是否全部完成
    func moveAside(to directoryName: String) async -> Bool {
        do {
            let result = try await environment.object.ledgerReset()
                .moveAside(targetName: directoryName)
            if result != .MOVED {
                AppLogger.persistence.error("共用資料庫沒有移開：\(result.description, privacy: .public)")
            }
            return result == .MOVED
        } catch {
            logFailure(of: "移開共用資料庫", error)
            return false
        }
    }

    /// 和 `moveAside(to:)` 相同，但不開啟被移開的資料庫，也不帶走遷移紀錄；開啟它可能讓 App 終止時使用
    ///
    /// - Parameter directoryName: 移開後的目錄名，要先記在狀態檔
    /// - Returns: 是否全部完成
    func moveAsideWithoutOpening(to directoryName: String) async -> Bool {
        do {
            let result = try await environment.object.ledgerReset()
                .moveAsideWithoutOpening(targetName: directoryName)
            if result != .MOVED {
                AppLogger.persistence.error("共用資料庫沒有移開：\(result.description, privacy: .public)")
            }
            return result == .MOVED
        } catch {
            logFailure(of: "移開共用資料庫", error)
            return false
        }
    }

    /// 記錄一個問題，相同的問題只留一筆；資料庫沒有開啟時不記錄
    ///
    /// - Parameter issue: 要記錄的問題
    func recordIssue(_ issue: MigrationIssue) async {
        do {
            _ = try await environment.object.migrationLedger().addIssues(findings: [issue.finding])
        } catch {
            logFailure(of: "記錄問題", error)
        }
    }

    /// 記錄一次在共用資料庫重做的寫入，結果不同或不明時連同問題一起記錄
    ///
    /// - Parameters:
    ///   - operationName: 操作名稱
    ///   - outcome: 重做的結果
    func recordWrite(_ operationName: String, _ outcome: MirroredWriteOutcome) async {
        var issue: MigrationIssue?
        switch outcome {
        case .same:
            break

        case .different(let difference):
            issue = MigrationIssue(
                .shadowResultMismatch,
                detail: difference.detail(of: operationName)
            )

        case .unknown:
            issue = MigrationIssue(.shadowResultUnknown, detail: operationName)
        }

        do {
            let isRecorded = try await environment.object.shadowJournal()
                .recordWrite(finding: issue?.finding)
            if !isRecorded {
                AppLogger.persistence.error("重做的寫入沒有記錄")
            }
        } catch {
            logFailure(of: "記錄重做的寫入", error)
        }
    }

    /// 記下影子期開始的時間，已經記過時不改
    func recordShadowStart() async {
        do {
            let isRecorded = try await environment.object.shadowJournal().recordStart()
            if !isRecorded {
                AppLogger.persistence.error("影子期開始的時間沒有記錄")
            }
        } catch {
            logFailure(of: "記錄影子期開始的時間", error)
        }
    }

    /// 在同一個交易記下一次比對的結果、差異與次數；資料不同時也標記為待重建
    ///
    /// - Parameter result: 比對的結果
    /// - Returns: 是否已經寫入；沒有寫入時不可以重建，否則差異就查不到了
    func recordComparison(_ result: LedgerComparisonResult) async -> Bool {
        do {
            let isRecorded = try await environment.object.shadowJournal().recordComparison(
                outcome: result.outcome.sharedOutcome,
                findings: result.issues.map(\.finding)
            )
            if !isRecorded {
                AppLogger.persistence.error("比對的結果沒有記錄")
            }
            return isRecorded
        } catch {
            logFailure(of: "記錄比對的結果", error)
            return false
        }
    }

    /// 記下一次公式對照的次數與不同的項目
    ///
    /// - Parameter mismatches: 不同的訂單與月份，全部相同時是空的
    func recordFormulaCheck(_ mismatches: [FormulaMismatch]) async {
        do {
            let isRecorded = try await environment.object.shadowJournal()
                .recordFormulaCheck(findings: mismatches.map(\.finding))
            if !isRecorded {
                AppLogger.persistence.error("公式對照的結果沒有記錄")
            }
        } catch {
            logFailure(of: "記錄公式對照的結果", error)
        }
    }

    /// 把匯入連續失敗的次數歸零
    func resetImportFailures() async {
        do {
            _ = try await environment.object.migrationLedger().resetImportFailures()
        } catch {
            logFailure(of: "重設匯入失敗次數", error)
        }
    }

    /// 記下一次落地的開始：次數加一，第一次時也記下冷備份的目錄名
    ///
    /// - Parameters:
    ///   - backupName: 還沒有記過目錄名時使用的名稱
    ///   - switchedAt: 改用共用資料庫為主的時間，資料庫記錄的較舊時補上
    /// - Returns: 包含這一次的次數與冷備份的目錄名，沒有寫入時為 `nil`
    func recordLandingAttempt(
        backupName: String,
        switchedAt: EpochMilliseconds
    ) async -> SharedLedgerStatus.Landing? {
        do {
            let attempt = try await environment.object.landingJournal().recordAttempt(
                plannedBackupName: backupName,
                switchedAtEpochMillis: switchedAt.value
            )
            guard let attempt else {
                AppLogger.persistence.error("落地的次數沒有記錄")
                return nil
            }
            return SharedLedgerStatus.Landing(
                attemptCount: Int(attempt.attemptCount),
                backupName: attempt.backupName
            )
        } catch {
            logFailure(of: "記錄落地的次數", error)
            return nil
        }
    }

    /// 記下對齊改動的筆數與冷備份的目錄名
    ///
    /// - Parameters:
    ///   - counts: 改動的筆數
    ///   - backupName: 落地之前的冷備份
    func recordAlignment(_ counts: ReverseAlignment.Counts, backupName: String) async {
        do {
            let isRecorded = try await environment.object.landingJournal().recordAlignment(
                insertedCount: Int32(clamping: counts.insertedCount),
                updatedCount: Int32(clamping: counts.updatedCount),
                removedCount: Int32(clamping: counts.removedCount),
                backupName: backupName
            )
            if !isRecorded {
                AppLogger.persistence.error("對齊的筆數沒有記錄")
            }
        } catch {
            logFailure(of: "記錄對齊的筆數", error)
        }
    }

    /// 記下落地沒有完成的原因，之後的啟動不再自動執行時仍說得出來
    ///
    /// - Parameter failure: 沒有完成的原因
    func recordLandingStop(_ failure: LandingFailure) async {
        guard let stop = failure.sharedStop.map({ KotlinReference($0) }) else {
            return
        }
        do {
            let isRecorded = try await environment.object.landingJournal()
                .recordStop(stop: stop.object)
            if !isRecorded {
                AppLogger.persistence.error("落地停下的原因沒有記錄")
            }
        } catch {
            logFailure(of: "記錄落地停下的原因", error)
        }
    }

    /// 計算同一次落地從 SwiftData 刪除了幾筆紀錄，包含中斷之前刪除的
    ///
    /// - Parameter backupName: 這次落地的冷備份目錄名，刪除的紀錄以它區分是哪一次
    /// - Returns: 記錄過的筆數，讀不到時為 0
    func countRemovals(recordedWith backupName: String) async -> Int {
        await status()?.issues.count { issue in
            issue.code == MigrationFindingCode.alignmentRemoved.rawValue
                && issue.detail == backupName
        } ?? 0
    }

    /// 記下資料已經寫回 SwiftData 的時間，並清掉還沒完成的落地
    ///
    /// - Parameter landedAt: 寫回完成的時間
    func finishLanding(at landedAt: EpochMilliseconds) async {
        do {
            let isRecorded = try await environment.object.landingJournal()
                .finish(landedAtEpochMillis: landedAt.value)
            if !isRecorded {
                AppLogger.persistence.error("寫回的時間沒有記錄")
            }
        } catch {
            logFailure(of: "記錄寫回的時間", error)
        }
    }

    /// 記下已經改用共用資料庫為主，並清除沒有完成的落地；中斷後可以重做
    ///
    /// - Parameters:
    ///   - switchedAt: 狀態檔記錄的切換時間，資料庫記錄的較舊時才改寫
    ///   - checksum: 切換當時的資料集 checksum，補寫時不知道，為 `nil`
    /// - Returns: 是否已經寫入；匯入沒有完成時不寫入
    func recordSwitch(at switchedAt: EpochMilliseconds, checksum: String?) async -> Bool {
        do {
            let isRecorded = try await environment.object.sharedPrimaryJournal()
                .recordSwitch(switchedAtEpochMillis: switchedAt.value, checksum: checksum)
            if !isRecorded {
                AppLogger.persistence.error("切換的時間沒有記錄")
            }
            return isRecorded
        } catch {
            logFailure(of: "記錄切換的時間", error)
            return false
        }
    }

    /// 在同一個交易記下切換後一次比對的結果、差異與次數，不標記為待重建
    ///
    /// - Parameters:
    ///   - result: 比對的結果
    ///   - plannedBackupName: 接著要對齊時使用的冷備份目錄名，不需要對齊時為 `nil`
    /// - Returns: 記錄之後的狀態；沒有寫入時為 `nil`，這時不可以對齊，否則差異就查不到了
    func recordPrimaryComparison(
        _ result: LedgerComparisonResult,
        plannedBackupName: String?
    ) async -> RecordedComparison? {
        do {
            let record = try await environment.object.sharedPrimaryJournal().recordComparison(
                outcome: result.outcome.sharedOutcome,
                findings: result.issues.map(\.finding),
                plannedBackupName: plannedBackupName
            )
            guard let record else {
                AppLogger.persistence.error("切換後比對的結果沒有記錄")
                return nil
            }
            return RecordedComparison(backupName: record.backupName)
        } catch {
            logFailure(of: "記錄切換後比對的結果", error)
            return nil
        }
    }

    /// 兩邊已經相同時結束對齊，並取代照片找不到的訂單清單
    ///
    /// - Parameter orderIDsMissingPhotos: 兩邊都沒有照片檔的訂單編號
    /// - Returns: 是否已經寫入
    func finishAlignment(orderIDsMissingPhotos: [String]) async -> Bool {
        do {
            let isRecorded = try await environment.object.sharedPrimaryJournal()
                .finishAlignment(orderIdsMissingPhotos: orderIDsMissingPhotos)
            if !isRecorded {
                AppLogger.persistence.error("對齊的結束沒有記錄")
            }
            return isRecorded
        } catch {
            logFailure(of: "記錄對齊的結束", error)
            return false
        }
    }

    /// 清理沒有訂單使用的照片檔；匯入還沒完成時共用模組不會清理
    func cleanUpPhotos() async {
        do {
            _ = try await environment.object.migrationLedger().cleanUpPhotos()
        } catch {
            logFailure(of: "清理照片", error)
        }
    }

    /// 建立一次匯入
    ///
    /// - Returns: 還沒開始的匯入
    func makeImportSession() -> KotlinReference<SharedMigration.LegacyImportSession> {
        KotlinReference(environment.object.makeLegacyImportSession())
    }
}

// MARK: - Private Method

private extension SharedLedger {

    /// 記下共用模組沒有以結果回報的錯誤
    ///
    /// - Parameters:
    ///   - operation: 失敗的操作
    ///   - error: 共用模組丟出的錯誤
    func logFailure(of operation: String, _ error: any Error) {
        AppLogger.persistence.error(
            "\(operation, privacy: .public)失敗：\(String(describing: error))"
        )
    }
}
