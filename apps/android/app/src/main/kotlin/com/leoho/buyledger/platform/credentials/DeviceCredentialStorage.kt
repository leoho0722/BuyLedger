package com.leoho.buyledger.platform.credentials

import com.google.android.gms.auth.blockstore.BlockstoreStatusCodes
import com.google.android.gms.common.api.ApiException
import com.google.android.gms.common.api.CommonStatusCodes
import com.google.android.gms.common.api.UnsupportedApiCallException
import com.leoho.buyledger.shared.capabilities.CredentialReadResult
import com.leoho.buyledger.shared.capabilities.CredentialStorageFailure
import com.leoho.buyledger.shared.capabilities.CredentialWriteResult
import com.leoho.buyledger.shared.capabilities.SecretText
import com.leoho.buyledger.shared.capabilities.SecureCredentialStorage
import com.leoho.buyledger.shared.coremodel.callPlatform

/**
 * 保存使用者自填的金鑰，只放在 Google 的 Block Store，不寫進 App 的檔案
 *
 * @property entries 存放的位置
 * @property keyPrefix 加在帳號名稱前面的文字；測試使用不同的值，不會動到使用者的金鑰
 * @property logWarning 記錄失敗，內容不含金鑰
 */
internal class DeviceCredentialStorage(
    private val entries: CredentialEntryStore,
    private val keyPrefix: String,
    private val logWarning: (String) -> Unit,
) : SecureCredentialStorage {

    /**
     * 讀取一把金鑰
     *
     * @param account 帳號名稱
     * @return 存過的金鑰；這台裝置不能使用時沒有地方存過，也算沒有
     */
    override suspend fun read(account: String): CredentialReadResult {
        if (!isAvailable("讀取")) return CredentialReadResult.Missing
        return attempt("讀取", onFailure = { CredentialReadResult.Failed(it) }) {
            entries.read(keyPrefix + account)
                ?.let { CredentialReadResult.Found(SecretText(it.decodeToString())) }
                ?: CredentialReadResult.Missing
        }
    }

    /**
     * 儲存一把金鑰；儲存的當下備份會端對端加密時才加入雲端備份，其他情況只留在這台裝置
     *
     * @param account 帳號名稱
     * @param credential 要儲存的金鑰
     * @return 儲存的結果
     */
    override suspend fun save(account: String, credential: SecretText): CredentialWriteResult =
        write("儲存") {
            entries.write(
                key = keyPrefix + account,
                bytes = credential.reveal().encodeToByteArray(),
                isBackedUpToCloud = entries.isBackupEndToEndEncrypted(),
            )
        }

    /**
     * 清除一把金鑰
     *
     * @param account 帳號名稱
     * @return 清除的結果
     */
    override suspend fun delete(account: String): CredentialWriteResult =
        write("清除") { entries.delete(keyPrefix + account) }

    /**
     * 執行一次寫入；這台裝置不能使用時不執行
     *
     * @param action 紀錄使用的動作名稱
     * @param operation 要執行的寫入
     * @return 寫入的結果
     */
    private suspend fun write(action: String, operation: suspend () -> Unit): CredentialWriteResult {
        if (!isAvailable(action)) return CredentialWriteResult.Failed(CredentialStorageFailure.UNAVAILABLE)
        return attempt(action, onFailure = { CredentialWriteResult.Failed(it) }) {
            operation()
            CredentialWriteResult.Succeeded
        }
    }

    /**
     * 確認這台裝置能不能使用，不能使用時留下紀錄
     *
     * @param action 紀錄使用的動作名稱
     * @return 可以呼叫 [entries] 的其他成員時為 `true`
     */
    private fun isAvailable(action: String): Boolean {
        val isAvailable = entries.isAvailable()
        if (!isAvailable) logWarning("${action}自填金鑰失敗，沒有可用的 Google Play services")
        return isAvailable
    }

    /**
     * 執行一次呼叫，把失敗記錄下來並轉成結果；只有自己被取消時才往外傳
     *
     * 沒有預期的例外只記錄種類：它的文字由系統產生，不能確定不含金鑰
     *
     * @param action 紀錄使用的動作名稱
     * @param onFailure 由失敗的原因得到結果
     * @param operation 要執行的呼叫
     * @return 呼叫的結果或失敗的結果
     */
    private suspend fun <Result> attempt(
        action: String,
        onFailure: (CredentialStorageFailure) -> Result,
        operation: suspend () -> Result,
    ): Result = callPlatform(
        onFailure = { error ->
            val (reason, failure) = when (error) {
                is ApiException -> "錯誤碼 ${error.statusCode}" to error.credentialStorageFailure
                // 舊版的 Google Play services 沒有 Block Store 的功能，它不是 `ApiException`；更新之前再試也不會成功
                is UnsupportedApiCallException ->
                    "Google Play services 的版本太舊" to CredentialStorageFailure.UNAVAILABLE
                else -> error.javaClass.simpleName to CredentialStorageFailure.FAILED
            }
            logWarning("${action}自填金鑰失敗，$reason")
            onFailure(failure)
        },
        call = operation,
    )

    /** 由系統的錯誤碼分辨再試有沒有用 */
    private val ApiException.credentialStorageFailure: CredentialStorageFailure
        get() = when (statusCode) {
            BlockstoreStatusCodes.FEATURE_NOT_SUPPORTED, CommonStatusCodes.API_NOT_CONNECTED ->
                CredentialStorageFailure.UNAVAILABLE
            else -> CredentialStorageFailure.FAILED
        }
}
