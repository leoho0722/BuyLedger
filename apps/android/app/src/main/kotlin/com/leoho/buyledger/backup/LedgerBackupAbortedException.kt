package com.leoho.buyledger.backup

import java.io.IOException

/**
 * 帳本資料庫毀損或沒有內容，所以中止這次備份；繼續備份會取代雲端上完整的那一份
 *
 * @param cause 檢查資料庫時發現的問題
 */
class LedgerBackupAbortedException(cause: Throwable) : IOException("帳本資料庫毀損或沒有內容，中止備份", cause)
