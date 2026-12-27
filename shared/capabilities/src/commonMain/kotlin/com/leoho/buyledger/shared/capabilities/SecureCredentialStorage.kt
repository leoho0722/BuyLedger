package com.leoho.buyledger.shared.capabilities

import com.leoho.buyledger.shared.coremodel.callPlatform
import kotlin.coroutines.cancellation.CancellationException

/** 平台的安全儲存沒有完成的原因 */
public enum class CredentialStorageFailure {

    /** 這台裝置不能使用安全儲存，再試也不會成功 */
    UNAVAILABLE,

    /** 其他錯誤，再試可能成功 */
    FAILED,
}

/** 讀取安全儲存的結果 */
public sealed interface CredentialReadResult {

    /**
     * 找到存過的金鑰
     *
     * @property credential 存過的金鑰
     */
    public data class Found(val credential: SecretText) : CredentialReadResult

    /** 沒有存過，或已經清除 */
    public data object Missing : CredentialReadResult

    /**
     * 讀取失敗，不知道有沒有存過
     *
     * @property reason 失敗的原因
     */
    public data class Failed(val reason: CredentialStorageFailure) : CredentialReadResult
}

/** 寫入安全儲存的結果 */
public sealed interface CredentialWriteResult {

    /** 寫入完成 */
    public data object Succeeded : CredentialWriteResult

    /**
     * 寫入失敗，原本的內容不變
     *
     * @property reason 失敗的原因
     */
    public data class Failed(val reason: CredentialStorageFailure) : CredentialWriteResult
}

/**
 * 平台保存使用者自填金鑰的安全儲存；後端發放的憑證只放記憶體，不使用它
 *
 * 帳號名稱一律用 [AiSummaryProviderOption.credentialAccount]，寫入與讀取的地方才會找到同一把
 *
 * 內容改變時不會通知，其他裝置也可能同步過來，所以每次使用前都要重新讀取，不可快取
 *
 * 失敗時由平台記錄原因，紀錄不可包含金鑰
 */
public interface SecureCredentialStorage {

    /**
     * 讀取一把金鑰
     *
     * @param account 帳號名稱，是供應商的代碼
     * @return 找到的金鑰、沒有存過或失敗的原因
     */
    public suspend fun read(account: String): CredentialReadResult

    /**
     * 儲存一把金鑰，已經有時換成新的
     *
     * @param account 帳號名稱，是供應商的代碼
     * @param credential 要儲存的金鑰
     * @return 儲存的結果
     */
    public suspend fun save(account: String, credential: SecretText): CredentialWriteResult

    /**
     * 清除一把金鑰；沒有存過時也算成功
     *
     * @param account 帳號名稱，是供應商的代碼
     * @return 清除的結果
     */
    public suspend fun delete(account: String): CredentialWriteResult
}

/**
 * 讀取一把金鑰，讀取失敗時視為沒有存過
 *
 * @param account 帳號名稱，是供應商的代碼
 * @return 存過的金鑰；沒有存過或讀取失敗時為 `null`
 * @throws CancellationException 呼叫端被取消時
 */
public suspend fun SecureCredentialStorage.readOrNull(account: String): SecretText? =
    callPlatform(onFailure = { null }) { (read(account) as? CredentialReadResult.Found)?.credential }

/**
 * 儲存一把金鑰，平台丟出的錯誤視為儲存失敗
 *
 * @param account 帳號名稱，是供應商的代碼
 * @param credential 要儲存的金鑰
 * @return 儲存的結果
 * @throws CancellationException 呼叫端被取消時
 */
public suspend fun SecureCredentialStorage.saveOrFailure(
    account: String,
    credential: SecretText,
): CredentialWriteResult = callPlatform<CredentialWriteResult>(
    onFailure = { CredentialWriteResult.Failed(CredentialStorageFailure.FAILED) },
) { save(account, credential) }

/**
 * 清除一把金鑰，平台丟出的錯誤視為清除失敗
 *
 * @param account 帳號名稱，是供應商的代碼
 * @return 清除的結果
 * @throws CancellationException 呼叫端被取消時
 */
public suspend fun SecureCredentialStorage.deleteOrFailure(account: String): CredentialWriteResult =
    callPlatform<CredentialWriteResult>(
        onFailure = { CredentialWriteResult.Failed(CredentialStorageFailure.FAILED) },
    ) { delete(account) }
