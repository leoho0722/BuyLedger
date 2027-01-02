//
//  MigrationOperations.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 執行遷移引擎交付的工作，並發布結束後的狀態
struct MigrationOperations: Sendable {

    // MARK: - Properties

    /// 遷移狀態檔
    let stateStore: MigrationStateStore

    /// 共用資料庫
    let ledger: SharedLedger

    /// 開啟與移開共用資料庫的方式
    let preparer: LedgerPreparer

    /// 主內容出現之前的準備
    let launch: LaunchPreparation

    /// 把 SwiftData 匯入共用資料庫的方式
    let importer: LegacyStoreImporter

    /// 刪掉過期的冷備份
    let backupRetention: ColdBackupRetention

    /// 讀出狀態頁顯示的內容
    let reporter: MigrationReporter
}

// MARK: - Internal Method

extension MigrationOperations {

    /// 執行一件工作
    ///
    /// - Parameters:
    ///   - request: 要執行的工作
    ///   - update: 更新目前的狀態
    func perform(_ request: MigrationRequest, update: MigrationEngine.Update) async {
        switch request {
        case .prepareLedger:
            let outcome = await launch.run {
                showProgress(update)
            }
            finishLaunch(outcome, update)

        case .resolveBlock(let resolution, let reason):
            showProgress(update)
            finishLaunch(await launch.resolve(resolution, from: reason), update)

        case .cleanUpAfterLaunch:
            await cleanUpAfterLaunch()

        case .refreshReport:
            await publishReport(update)
        }
    }
}

// MARK: - Private Method

private extension MigrationOperations {

    /// 顯示準備中的畫面，狀態頁也顯示進行中
    ///
    /// - Parameter update: 更新目前的狀態
    func showProgress(_ update: MigrationEngine.Update) {
        update { status in
            status.gate = .preparing
            status.mode = .importing
        }
    }

    /// 顯示阻擋畫面或主內容；阻擋時狀態頁顯示和畫面相同的原因
    ///
    /// - Parameters:
    ///   - outcome: 準備的結果
    ///   - update: 更新目前的狀態
    func finishLaunch(_ outcome: LaunchPreparation.Outcome, _ update: MigrationEngine.Update) {
        switch outcome {
        case .entered(let access):
            update { status in
                status.mode = .sharedPrimary
                status.legacyData = access.status?.isLegacyStoreAbsent == true
                    ? .absent
                    : .imported
                status.gate = .ready
            }

        case .blocked(let block):
            update { status in
                status.mode = .needsAttention(block.reason.attentionReason)
                status.gate = .blocked(block)
            }

        case .requireLegacyStoreRecovery:
            update { status in
                status.mode = .needsAttention(.legacyStoreUnavailable)
                status.gate = .legacyStoreUnavailable
            }
        }
    }

    /// 主內容出現之後，刪掉匯入留下的暫時檔案、過期的冷備份與沒有訂單使用的照片
    func cleanUpAfterLaunch() async {
        importer.removeUnfinishedBackups()
        if case .established(let state) = stateStore.access {
            backupRetention.removeExpiredBackups(state: state)
        }
        await ledger.cleanUpPhotos()
    }

    /// 重新讀出狀態頁的內容並發布
    ///
    /// - Parameter update: 更新目前的狀態
    func publishReport(_ update: MigrationEngine.Update) async {
        let report = await reporter.makeReport()
        update { $0.report = report }
    }
}
