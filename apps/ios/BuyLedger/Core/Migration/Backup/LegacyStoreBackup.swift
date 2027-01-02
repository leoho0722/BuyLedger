//
//  LegacyStoreBackup.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import OSLog

/// 再匯入已經退役的 SwiftData 之前，為它寫的冷備份
struct LegacyStoreBackup: Sendable {

    // MARK: - Properties

    /// SwiftData 的資料庫檔案；測試把資料只放在記憶體時為 `nil`，不檢查空間也不備份
    let storeFile: LegacyStoreFile?
}

// MARK: - Internal Method

extension LegacyStoreBackup {

    /// 刪掉寫到一半的備份，並確認空間放得下這份備份與接下來的匯入
    ///
    /// - Returns: 空間不足時需要的位元組數，放得下時為 `nil`
    func requiredByteCountIfSpaceIsInsufficient() -> Int64? {
        guard let storeFile else {
            return nil
        }
        do {
            try storeFile.backup.removeUnfinishedBackups()
        } catch {
            AppLogger.persistence.error("沒有刪掉寫到一半的冷備份：\(String(describing: error))")
        }

        let requiredByteCount = storeFile.byteCount + storeFile.requiredByteCountForImport
        return storeFile.hasSpace(for: requiredByteCount) ? nil : requiredByteCount
    }

    /// 寫一份冷備份
    ///
    /// - Returns: 備份是否已經寫好
    func write() -> Bool {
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
            let name = storeFile.backup.makeName(for: .retiredStoreImport)
            try storeFile.backup.prepareBackup(named: name)
            return true
        } catch {
            AppLogger.persistence.error("冷備份失敗：\(String(describing: error))")
            return false
        }
    }
}
