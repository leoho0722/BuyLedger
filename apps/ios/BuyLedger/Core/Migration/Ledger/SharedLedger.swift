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

    /// 開啟共用資料庫，還沒有時建立空的；已經有檔案卻打不開時不會覆寫
    ///
    /// - Returns: 之後是否可以讀寫
    func openOrCreate() async -> Bool {
        do {
            let isOpen = try await environment.object.migrationLedger().openOrCreate()
            if !isOpen {
                AppLogger.persistence.error("共用資料庫沒有建立")
            }
            return isOpen
        } catch {
            logFailure(of: "建立共用資料庫", error)
            return false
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
    /// - Returns: 檢查的結果；沒有開啟、讀寫失敗或檢查中斷時是沒有檢查完，不當成毀損
    func checkIntegrity() async -> LaunchConditions.LedgerIntegrity {
        do {
            let result = try await environment.object.ledgerInspector().checkIntegrity()
            if result != .PASSED {
                AppLogger.persistence.error(
                    "共用資料庫的檢查結果不是通過：\(result.description, privacy: .public)"
                )
            }
            switch result {
            case .PASSED:
                return .intact

            case .DAMAGED:
                return .damaged

            case .NOT_COMPLETED, .DATABASE_UNAVAILABLE:
                return .notCompleted
            }
        } catch {
            logFailure(of: "檢查共用資料庫", error)
            return .notCompleted
        }
    }

    /// 把整個共用資料庫的目錄改名，並在原本的位置建立空的資料庫；中斷後以同一個名稱再呼叫會接著做
    ///
    /// - Parameters:
    ///   - directoryName: 移開後的目錄名，要先記在狀態檔
    ///   - retirement: 狀態檔記錄的退役，優先於被移開的資料庫的紀錄；沒有時為 `nil`，這時沿用被移開的資料庫的紀錄
    /// - Returns: 是否全部完成
    func moveAside(
        to directoryName: String,
        retirement: LegacyStoreRetirement?
    ) async -> Bool {
        do {
            let result = try await environment.object.ledgerReset().moveAside(
                targetName: directoryName,
                retirement: retirement?.sharedRetirement
            )
            if result != .MOVED {
                AppLogger.persistence.error("共用資料庫沒有移開：\(result.description, privacy: .public)")
            }
            return result == .MOVED
        } catch {
            logFailure(of: "移開共用資料庫", error)
            return false
        }
    }

    /// 和 `moveAside(to:retirement:)` 相同，但不開啟被移開的資料庫，也不帶走它的遷移紀錄；開啟它可能讓 App 終止時使用
    ///
    /// - Parameters:
    ///   - directoryName: 移開後的目錄名，要先記在狀態檔
    ///   - retirement: 狀態檔記錄的退役，寫進新的資料庫；沒有時為 `nil`
    /// - Returns: 是否全部完成
    func moveAsideWithoutOpening(
        to directoryName: String,
        retirement: LegacyStoreRetirement?
    ) async -> Bool {
        do {
            let result = try await environment.object.ledgerReset().moveAsideWithoutOpening(
                targetName: directoryName,
                retirement: retirement?.sharedRetirement
            )
            if result != .MOVED {
                AppLogger.persistence.error("共用資料庫沒有移開：\(result.description, privacy: .public)")
            }
            return result == .MOVED
        } catch {
            logFailure(of: "移開共用資料庫", error)
            return false
        }
    }

    /// 記下這台裝置沒有 SwiftData 資料庫，帳本從空白開始；已經記過時保留原本的時間
    ///
    /// - Returns: 是否已經寫入
    func markLegacyStoreAbsent() async -> Bool {
        do {
            return try await environment.object.migrationLedger().markLegacyStoreAbsent()
        } catch {
            logFailure(of: "記錄沒有 SwiftData 資料庫", error)
            return false
        }
    }

    /// 記下使用者選擇以空白帳本開始；已經記過時保留原本的時間
    ///
    /// - Returns: 是否已經寫入
    func markStartedEmpty() async -> Bool {
        do {
            return try await environment.object.migrationLedger().markStartedEmpty()
        } catch {
            logFailure(of: "記錄以空白帳本開始", error)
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

    /// 在同一個交易記下切換之前一次比對的結果與差異；資料不同時也標記為待重建
    ///
    /// - Parameter result: 比對的結果
    /// - Returns: 是否已經寫入；沒有寫入時不可以重建，否則差異就查不到了
    func recordComparison(_ result: LedgerComparisonResult) async -> Bool {
        do {
            let isRecorded = try await environment.object.primarySwitchJournal().recordComparison(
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

    /// 記下改回以 SwiftData 為主的時間，並清除之前的版本沒有完成的寫回
    ///
    /// - Parameter landedAt: 狀態檔記錄的時間
    func recordLanding(at landedAt: EpochMilliseconds) async {
        do {
            let isRecorded = try await environment.object.primarySwitchJournal()
                .recordLanding(landedAtEpochMillis: landedAt.value)
            if !isRecorded {
                AppLogger.persistence.error("改回以 SwiftData 為主的時間沒有記錄")
            }
        } catch {
            logFailure(of: "記錄改回以 SwiftData 為主的時間", error)
        }
    }

    /// 在同一個交易記下已經改用共用資料庫為主與 SwiftData 的退役，並清除之前的版本的統計與沒有完成的寫回；
    /// 中斷後可以重做
    ///
    /// - Parameters:
    ///   - switchedAt: 狀態檔記錄的切換時間，資料庫記錄的較舊時才改寫
    ///   - checksum: 切換當時的資料集 checksum，補寫時不知道，為 `nil`
    ///   - retirement: 狀態檔記錄的退役，沒有時為 `nil`，這時不改動資料庫的退役與統計
    ///   - issue: 退役時要記錄的問題，沒有時為 `nil`
    /// - Returns: 是否已經寫入；沒有任何完成標記時不寫入
    func recordSwitch(
        at switchedAt: EpochMilliseconds,
        checksum: String?,
        retirement: LegacyStoreRetirement?,
        issue: MigrationIssue? = nil
    ) async -> Bool {
        do {
            let isRecorded = try await environment.object.primarySwitchJournal().recordSwitch(
                switchedAtEpochMillis: switchedAt.value,
                checksum: checksum,
                retirement: retirement?.sharedRetirement,
                findings: [issue?.finding].compactMap(\.self)
            )
            if !isRecorded {
                AppLogger.persistence.error("切換的時間沒有記錄")
            }
            return isRecorded
        } catch {
            logFailure(of: "記錄切換的時間", error)
            return false
        }
    }

    /// 清理沒有訂單使用的照片檔；沒有任何完成標記時共用模組不會清理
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
