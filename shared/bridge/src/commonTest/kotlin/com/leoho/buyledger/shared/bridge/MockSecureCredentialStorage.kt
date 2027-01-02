package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.capabilities.CredentialReadResult
import com.leoho.buyledger.shared.capabilities.CredentialWriteResult
import com.leoho.buyledger.shared.capabilities.SecretText
import com.leoho.buyledger.shared.capabilities.SecureCredentialStorage

/** 測試組裝用的安全儲存：一直沒有存過金鑰，寫入一律成功但不保留 */
internal class MockSecureCredentialStorage : SecureCredentialStorage {

    /**
     * 固定回報沒有存過
     *
     * @param account 不使用
     * @return 固定為 [CredentialReadResult.Missing]
     */
    override suspend fun read(account: String): CredentialReadResult = CredentialReadResult.Missing

    /**
     * 固定回報儲存成功
     *
     * @param account 不使用
     * @param credential 不使用
     * @return 固定為 [CredentialWriteResult.Succeeded]
     */
    override suspend fun save(account: String, credential: SecretText): CredentialWriteResult =
        CredentialWriteResult.Succeeded

    /**
     * 固定回報清除成功
     *
     * @param account 不使用
     * @return 固定為 [CredentialWriteResult.Succeeded]
     */
    override suspend fun delete(account: String): CredentialWriteResult = CredentialWriteResult.Succeeded
}
