//
//  LegacyStoreBackup.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import OSLog

/// 改寫 SwiftData 或改回以它為主之前，為它寫的冷備份
struct LegacyStoreBackup: Sendable {

    // MARK: - Properties

    /// SwiftData 的資料庫檔案；測試把資料只放在記憶體時為 `nil`，不檢查空間也不備份
    let storeFile: LegacyStoreFile?

    /// 為了什麼而寫，決定備份的目錄名
    let purpose: MigrationBackupPurpose
}

// MARK: - Internal Method

extension LegacyStoreBackup {

    /// 刪掉寫到一半的備份，並確認空間放得下一份新的
    ///
    /// - Parameter recordedName: 之前記下的目錄名；那一份已經寫好時沿用，不需要空間
    /// - Returns: 空間不足時的阻擋原因
    func insufficientSpaceReason(reusing recordedName: String?) -> LaunchBlockReason? {
        guard let storeFile else {
            return nil
        }
        do {
            try storeFile.backup.removeUnfinishedBackups()
        } catch {
            AppLogger.persistence.error("沒有刪掉寫到一半的冷備份：\(String(describing: error))")
        }

        if let recordedName, storeFile.backup.hasBackup(named: recordedName) {
            return nil
        }
        let requiredByteCount = storeFile.byteCount
        return storeFile.hasSpace(for: requiredByteCount)
            ? nil
            : .insufficientSpace(requiredByteCount: requiredByteCount)
    }

    /// 產生一份新備份的目錄名
    ///
    /// - Returns: 帶著目前時間的目錄名，資料只在記憶體時是空字串
    func makeName() -> String {
        storeFile?.backup.makeName(for: purpose) ?? ""
    }

    /// 寫好指定名稱的備份，已經寫好時沿用
    ///
    /// - Parameter name: 備份的目錄名
    /// - Returns: 備份是否已經寫好
    func prepare(named name: String) -> Bool {
        guard let storeFile else {
#if DEBUG
            AppLogger.persistence.info("SwiftData 只在記憶體，略過冷備份")
            return true
#else
            // 正式版的資料一定在檔案裡，沒有檔案可以備份時不繼續
            return false
#endif
        }

        do {
            try storeFile.backup.prepareBackup(named: name)
            return true
        } catch {
            AppLogger.persistence.error("冷備份失敗：\(String(describing: error))")
            return false
        }
    }
}
