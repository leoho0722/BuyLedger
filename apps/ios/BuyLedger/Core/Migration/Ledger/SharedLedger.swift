//
//  SharedLedger.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedMigration
import OSLog

/// 共用資料庫的遷移操作，把共用模組的結果轉成 App 的型別
struct SharedLedger: Sendable {

    // MARK: - Properties

    /// 共用模組的物件
    let environment: KotlinReference<SharedEnvironment>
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
                return .unopenable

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

    /// 讀取遷移狀態；資料庫沒有開啟時才開啟，用來分辨檔案不在、打不開與讀不出來
    ///
    /// - Returns: 開啟與讀取的結果
    func readAccess() async -> SharedLedgerAccess {
        guard let status = await status() else {
            return await open()
        }
        return .readable(status)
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

    /// 記錄一筆「狀態檔遺失」的問題
    func recordMissingStateFile() async {
        do {
            _ = try await environment.object.migrationLedger()
                .addIssues(findings: [MigrationIssue(.migrationStateMissing).finding])
        } catch {
            logFailure(of: "記錄狀態檔遺失", error)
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

    /// 把匯入連續失敗的次數歸零
    func resetImportFailures() async {
        do {
            _ = try await environment.object.migrationLedger().resetImportFailures()
        } catch {
            logFailure(of: "重設匯入失敗次數", error)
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
