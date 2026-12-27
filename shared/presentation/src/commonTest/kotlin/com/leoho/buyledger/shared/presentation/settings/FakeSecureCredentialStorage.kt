package com.leoho.buyledger.shared.presentation.settings

import com.leoho.buyledger.shared.capabilities.CredentialReadResult
import com.leoho.buyledger.shared.capabilities.CredentialStorageFailure
import com.leoho.buyledger.shared.capabilities.CredentialWriteResult
import com.leoho.buyledger.shared.capabilities.SecretText
import com.leoho.buyledger.shared.capabilities.SecureCredentialStorage

/** 記憶體內的安全儲存，讀取與寫入的失敗由測試決定 */
internal class FakeSecureCredentialStorage : SecureCredentialStorage {

    /** 依帳號名稱存過的金鑰 */
    val credentials = mutableMapOf<String, SecretText>()

    /** 讀取失敗的原因；沒有設定時照存過的內容回報 */
    var readFailure: CredentialStorageFailure? = null

    /** 寫入失敗的原因；沒有設定時寫入成功 */
    var writeFailure: CredentialStorageFailure? = null

    /** 讀出結果之後、回報之前執行的內容，測試用它讓讀取停在舊的結果 */
    var beforeReadResult: suspend () -> Unit = {}

    /** 寫入之前執行的內容，測試用它讓寫入停住或丟出錯誤 */
    var beforeWrite: suspend () -> Unit = {}

    /**
     * 讀取存過的金鑰
     *
     * @param account 帳號名稱
     * @return 存過的金鑰、沒有存過或 [readFailure]
     */
    override suspend fun read(account: String): CredentialReadResult {
        val result = readFailure?.let { CredentialReadResult.Failed(it) }
            ?: credentials[account]?.let { CredentialReadResult.Found(it) }
            ?: CredentialReadResult.Missing
        beforeReadResult()
        return result
    }

    /**
     * 儲存金鑰
     *
     * @param account 帳號名稱
     * @param credential 要儲存的金鑰
     * @return 成功或 [writeFailure]
     */
    override suspend fun save(account: String, credential: SecretText): CredentialWriteResult =
        write { credentials[account] = credential }

    /**
     * 清除金鑰
     *
     * @param account 帳號名稱
     * @return 成功或 [writeFailure]
     */
    override suspend fun delete(account: String): CredentialWriteResult = write { credentials.remove(account) }

    /**
     * 執行一次寫入
     *
     * @param change 成功時對保存內容的修改
     * @return 成功或 [writeFailure]
     */
    private suspend fun write(change: () -> Unit): CredentialWriteResult {
        beforeWrite()
        writeFailure?.let { return CredentialWriteResult.Failed(it) }
        change()
        return CredentialWriteResult.Succeeded
    }
}
