package com.leoho.buyledger.shared.capabilities

/**
 * 依指定的內容回應的安全儲存
 *
 * @property onRead 讀取的結果，參數是帳號名稱
 * @property onWrite 儲存與清除的結果
 */
internal class StubSecureCredentialStorage(
    private val onRead: (String) -> CredentialReadResult = { CredentialReadResult.Missing },
    private val onWrite: () -> CredentialWriteResult = { CredentialWriteResult.Succeeded },
) : SecureCredentialStorage {

    /**
     * 回報指定的讀取結果
     *
     * @param account 帳號名稱
     * @return [onRead] 的結果
     */
    override suspend fun read(account: String): CredentialReadResult = onRead(account)

    /**
     * 回報指定的寫入結果
     *
     * @param account 沒有使用
     * @param credential 沒有使用
     * @return [onWrite] 的結果
     */
    override suspend fun save(account: String, credential: SecretText): CredentialWriteResult = onWrite()

    /**
     * 回報指定的寫入結果
     *
     * @param account 沒有使用
     * @return [onWrite] 的結果
     */
    override suspend fun delete(account: String): CredentialWriteResult = onWrite()
}
