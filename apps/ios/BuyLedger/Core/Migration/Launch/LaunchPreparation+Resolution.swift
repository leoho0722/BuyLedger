//
//  LaunchPreparation+Resolution.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import OSLog

// MARK: - Internal Method

/// 使用者在阻擋畫面選了動作之後的處理；會改變或看不到資料的動作只在這裡執行，自動的啟動不會做
extension LaunchPreparation {

    /// 執行使用者選的動作，再判斷一次能不能顯示主內容
    ///
    /// - Parameters:
    ///   - resolution: 選擇的動作
    ///   - reason: 做選擇時畫面顯示的原因
    /// - Returns: 準備的結果；動作沒有做成時維持同一個原因並說明
    func resolve(
        _ resolution: LaunchResolution,
        from reason: LaunchBlockReason
    ) async -> Outcome {
        switch resolution {
        case .retry, .recoverLegacyStore:
            // SwiftData 的檔案由 `MigrationLaunchPreparer` 直接搬移，之後要重新啟動；送到這裡時只再判斷一次
            await run(allowing: resolution.allowances)

        case .continueWithLocalData:
            await continueWithLocalData(from: reason)

        case .moveSharedLedgerAside:
            await moveSharedLedgerAside(from: reason)

        case .restoreFromSharedLedger:
            await restoreFromSharedLedger(from: reason)

        case .startEmpty:
            await startEmpty(from: reason)

        case .importRetiredStore:
            await importRetiredStore(from: reason)
        }
    }
}

// MARK: - Private Method

private extension LaunchPreparation {

    /// 狀態檔讀不到：依這台裝置上的資料寫一份新的，原本的檔案改名保留，再重新判斷
    ///
    /// 共用資料庫的紀錄能確定它是主要來源或 SwiftData 已經退役時，只用紀錄重建狀態檔；不能確定又有 SwiftData 時，
    /// 移開共用資料庫保留，之後匯入 SwiftData。共用資料庫可能是唯一有訂單的一份時不移開，重建狀態檔之後由使用者選擇
    ///
    /// - Parameter reason: 做選擇時畫面顯示的原因
    /// - Returns: 準備的結果；新的狀態檔寫不出來時沒有改變，維持同一個原因
    func continueWithLocalData(from reason: LaunchBlockReason) async -> Outcome {
        let timestamp = now().formatted(.compactUTCTimestamp)
        let fileName = "BuyLedger-migration-state-unreadable-\(timestamp).json"
        let status = await ledger.status()
        var isMoveNeeded = legacyStore.hasStore && preparer.hasLedgerDirectory()
            && status?.canRebuildState != true
        if isMoveNeeded, let status, await isOnlyLedgerWithOrders(status) {
            // 之後 SwiftData 又讀得到訂單時，重建之前也要先移開，不就地清空
            guard preparer.setKeepsLedgerOnRebuild(true) else {
                return .blocked(await makeUnrecordedBlock(reason))
            }
            isMoveNeeded = false
        }
        do throws(MigrationStateError) {
            if isMoveNeeded {
                try stateStore.replaceUnusableState(
                    movingAsideTo: preparer.makeMovedAsideDirectoryName(),
                    retainingFileAs: fileName
                )
            } else {
                try stateStore.discardUnreadableFile(retainingAs: fileName)
            }
        } catch {
            logStateFailure(error)
            return .blocked(await makeUnrecordedBlock(reason))
        }
        return await finish(with: finishMove(for: .continueWithLocalData), from: reason)
    }

    /// 開啟 SwiftData 計算訂單，判斷共用資料庫是不是可能唯一有訂單的一份
    ///
    /// - Parameter status: 共用資料庫的遷移狀態
    /// - Returns: 共用資料庫有訂單，而 SwiftData 沒有訂單、打不開或讀不到筆數時為 `true`
    func isOnlyLedgerWithOrders(_ status: SharedLedgerStatus) async -> Bool {
        guard status.orderCount > 0 else {
            return false
        }
        legacyStore.open()
        return await legacyOrderCount() ?? 0 == 0
    }

    /// 把共用資料庫移開保留，再重新判斷；依 SwiftData 的狀況接著匯入、全新開始，或再由使用者決定
    ///
    /// - Parameter reason: 做選擇時畫面顯示的原因
    /// - Returns: 準備的結果；空間不夠接著匯入或狀態檔寫不進去時沒有改變，移開之後同一個原因還在時說明沒有做成
    func moveSharedLedgerAside(from reason: LaunchBlockReason) async -> Outcome {
        if case .legacyStoreEmpty = reason, legacyStore.access == .opened,
           let storeFile = switching.importer.storeFile {
            // 移開之後才發現不能匯入，就不能再選擇還原，所以先確認空間
            switching.importer.removeUnfinishedBackups()
            let requiredByteCount = storeFile.requiredByteCountForImport
            guard storeFile.hasSpace(for: requiredByteCount) else {
                return await makeInsufficientSpaceOutcome(requiredByteCount: requiredByteCount)
            }
        }
        guard preparer.recordMoveAside(isConfirmed: true) != nil else {
            return .blocked(await makeUnrecordedBlock(reason))
        }
        return await finish(with: finishMove(for: .moveSharedLedgerAside), from: reason)
    }

    /// 沒有訂單可以匯入時，使用共用資料庫的資料：記為主要來源並記下 SwiftData 退役，不寫入 SwiftData
    ///
    /// - Parameter reason: 做選擇時畫面顯示的原因
    /// - Returns: 準備的結果；讀不到兩邊上次相同的時間或狀態檔寫不進去時沒有改變
    func restoreFromSharedLedger(from reason: LaunchBlockReason) async -> Outcome {
        let extent: LegacyDataExtent
        if legacyStore.access == .missing {
            extent = .noStore
        } else {
            // 這次沒有比對兩邊，SwiftData 的資料只能算到上次相同的時候
            let status = await ledger.status()
            guard let dataThrough = status?.lastMatchedAt ?? status?.startedEmptyAt else {
                return .blocked(await makeFailedBlock(reason))
            }
            extent = .through(dataThrough)
        }
        if legacyStore.access == .opened {
            try? await switching.copyCurrencyCache() // 原因已經記錄；幣別可以重新下載，不擋還原
        }
        do throws(MigrationStateError) {
            try await switching.recorder.recordSwitch(legacyData: extent)
        } catch {
            logStateFailure(error)
            return .blocked(await makeUnrecordedBlock(reason))
        }
        // 共用資料庫已經是主要來源，之後不會就地清空它
        preparer.setKeepsLedgerOnRebuild(false)
        return await run(allowing: LaunchResolution.restoreFromSharedLedger.allowances)
    }

    /// SwiftData 已經退役，以空白帳本開始：先在空的共用資料庫記下這個選擇，再改寫狀態檔
    ///
    /// - Parameter reason: 做選擇時畫面顯示的原因
    /// - Returns: 準備的結果；途中失敗時共用資料庫仍不是主要來源，下次啟動再由使用者決定
    func startEmpty(from reason: LaunchBlockReason) async -> Outcome {
        guard let retirement = preparer.validRetirement else {
            return await run(allowing: LaunchResolution.startEmpty.allowances)
        }
        if let outcome = await prepareReplacement(for: .startEmpty, from: reason, reusing: {
            $0.isEmpty
        }) {
            return outcome
        }
        guard await ledger.markStartedEmpty() else {
            return .blocked(await makeFailedBlock(reason))
        }

        do throws(MigrationStateError) {
            try await switching.recorder.recordSwitch(legacyData: .through(retirement.dataThrough))
        } catch {
            logStateFailure(error)
            return .blocked(await makeUnrecordedBlock(reason))
        }
        return await finish(
            with: run(allowing: LaunchResolution.startEmpty.allowances),
            from: reason
        )
    }

    /// 再匯入一次已經退役的 SwiftData；匯入之前先寫一份冷備份
    ///
    /// - Parameter reason: 做選擇時畫面顯示的原因
    /// - Returns: 準備的結果；空間不夠時說明需要多少，其他原因沒有做成時維持同一個原因
    func importRetiredStore(from reason: LaunchBlockReason) async -> Outcome {
        guard let retirement = preparer.validRetirement, legacyStore.hasStore else {
            return await run(allowing: LaunchResolution.importRetiredStore.allowances)
        }
        // 原始備份可能是第一次匯入時寫的，之後 SwiftData 又改過，這裡另外備份一份
        let backup = LegacyStoreBackup(storeFile: switching.importer.storeFile)
        if let requiredByteCount = backup.requiredByteCountIfSpaceIsInsufficient() {
            return await makeInsufficientSpaceOutcome(requiredByteCount: requiredByteCount)
        }
        guard backup.write() else {
            return .blocked(await makeFailedBlock(reason))
        }
        // 上次匯入完成、狀態檔還沒改寫就中斷時沿用那一份，比對相同就不用再匯入
        if let outcome = await prepareReplacement(for: .importRetiredStore, from: reason, reusing: {
            $0.isEmpty || ($0.importCompletedAt != nil && $0.switchedAt == nil)
        }) {
            return outcome
        }
        guard legacyStore.open() == .opened else {
            return .blocked(await makeFailedBlock(reason))
        }

        guard let status = await ledger.status() else {
            return .blocked(await makeFailedBlock(reason))
        }

        forgetMismatch()
        let isLedgerReused = !status.isEmpty
        var switchOutcome = await importAgain(retirement, canRebuild: !isLedgerReused)
        if isLedgerReused, switchOutcome != .switched,
           await ledger.status()?.isRebuildPending == true {
            // 沿用的那一份和 SwiftData 不同，可能有只存在那裡的訂單，移開保留之後才匯入
            if let outcome = await prepareReplacement(
                for: .importRetiredStore,
                from: reason,
                reusing: { $0.isEmpty }
            ) {
                return outcome
            }
            switchOutcome = await importAgain(retirement, canRebuild: true)
        }
        if switchOutcome == .aborted(.insufficientSpace),
           let storeFile = switching.importer.storeFile {
            let requiredByteCount = storeFile.requiredByteCountForImport
            return await makeInsufficientSpaceOutcome(requiredByteCount: requiredByteCount)
        }
        return await finish(
            with: run(allowing: LaunchResolution.importRetiredStore.allowances),
            from: reason
        )
    }

    /// 把已經退役的 SwiftData 匯入現在的共用資料庫並切換，資料日期不變
    ///
    /// - Parameters:
    ///   - retirement: 這次匯入之前的退役紀錄
    ///   - canRebuild: 兩邊不同時是否可以清空共用資料庫再匯入
    /// - Returns: 切換的結果
    func importAgain(
        _ retirement: LegacyStoreRetirement,
        canRebuild: Bool
    ) async -> SwitchProcedure.Outcome {
        await switching.run(
            from: await ledger.status().map { .readable($0) } ?? .unreadable,
            legacyData: .through(retirement.dataThrough),
            canRebuild: canRebuild
        )
    }

    /// SwiftData 已經退役時，備妥要用來開始的共用資料庫；有內容或不能用的先移開保留，不清空
    ///
    /// - Parameters:
    ///   - resolution: 使用者選的動作
    ///   - reason: 做選擇時畫面顯示的原因
    ///   - isReusable: 判斷現在的共用資料庫能不能直接使用
    /// - Returns: 沒有備妥時要顯示的結果，備妥時為 `nil`
    func prepareReplacement(
        for resolution: LaunchResolution,
        from reason: LaunchBlockReason,
        reusing isReusable: (SharedLedgerStatus) -> Bool
    ) async -> Outcome? {
        guard preparer.hasLedgerDirectory() else {
            return await preparer.createLedger() ? nil : .blocked(await makeFailedBlock(reason))
        }
        // 使用者已經選擇重新開始：沒有檢查完的也移開保留，不拿不確定的檔案來用
        if let status = await ledger.status(), isReusable(status),
           await ledger.checkIntegrity() == .intact {
            return nil
        }
        guard preparer.recordMoveAside(isConfirmed: true) != nil else {
            return .blocked(await makeUnrecordedBlock(reason))
        }

        // 移開之後 SwiftData 仍是退役的，會回到同一個原因，並開著新的共用資料庫
        let outcome = await finishMove(for: resolution)
        guard case .blocked(let block) = outcome, block.reason == reason else {
            return outcome
        }
        return await ledger.status()?.isEmpty == true
            ? nil
            : .blocked(await makeFailedBlock(reason))
    }

    /// 接著做完已經記在狀態檔的移開，再判斷一次；之前一直在開啟時終止的，不開啟就移開
    ///
    /// - Parameter resolution: 使用者選的動作
    /// - Returns: 準備的結果
    func finishMove(for resolution: LaunchResolution) async -> Outcome {
        if case .established(let state) = stateStore.access,
           state.pendingMoveAsideDirectoryName != nil, preparer.isSuspended {
            guard await preparer.moveAsideWithoutOpening() else {
                return .blocked(await makeBlock(.moveAsideUnfinished))
            }
        }
        return await run(allowing: resolution.allowances)
    }

    /// 使用者選的動作做完之後的結果
    ///
    /// - Parameters:
    ///   - outcome: 再判斷一次的結果
    ///   - reason: 做選擇時畫面顯示的原因
    /// - Returns: 同一個原因還在時，畫面說明沒有做成
    func finish(with outcome: Outcome, from reason: LaunchBlockReason) async -> Outcome {
        guard case .blocked(let block) = outcome, block.reason == reason else {
            return outcome
        }
        return .blocked(await makeFailedBlock(reason))
    }

    /// 使用者選的動作因為空間不夠而沒有開始；重試會再判斷一次，回到原本的選擇
    ///
    /// - Parameter requiredByteCount: 需要的位元組數
    /// - Returns: 說明需要多少空間的阻擋畫面
    func makeInsufficientSpaceOutcome(requiredByteCount: Int64) async -> Outcome {
        .blocked(await makeBlock(.insufficientSpace(requiredByteCount: requiredByteCount)))
    }

    /// 組出使用者選的動作沒有做完時的阻擋畫面
    ///
    /// - Parameter reason: 做選擇時顯示的原因
    /// - Returns: 帶著說明的內容
    func makeFailedBlock(_ reason: LaunchBlockReason) async -> LaunchBlock {
        var block = await makeBlock(reason)
        block.hasFailedResolution = true
        return block
    }

    /// 組出使用者的選擇沒有寫進狀態檔時的阻擋畫面
    ///
    /// - Parameter reason: 做選擇時顯示的原因
    /// - Returns: 維持同一個原因並說明沒有做成；不能確定檔案的內容時改為讀不到狀態檔，重試才會重新讀取
    func makeUnrecordedBlock(_ reason: LaunchBlockReason) async -> LaunchBlock {
        if case .stateFileUnreadable = reason {
            return await makeFailedBlock(reason)
        }
        guard stateStore.access != .unreadable else {
            let canRebuildState = await ledger.status()?.canRebuildState ?? false
            return await makeBlock(.stateFileUnreadable(canRebuildFromLedger: canRebuildState))
        }
        return await makeFailedBlock(reason)
    }

    /// 記下狀態檔沒有寫入的原因
    ///
    /// - Parameter error: 狀態檔的錯誤
    func logStateFailure(_ error: MigrationStateError) {
        AppLogger.persistence.error("遷移狀態沒有更新：\(String(describing: error))")
    }
}
