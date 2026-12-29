package com.leoho.buyledger.platform.credentials

import android.content.Context
import com.google.android.gms.auth.blockstore.Blockstore
import com.google.android.gms.auth.blockstore.DeleteBytesRequest
import com.google.android.gms.auth.blockstore.RetrieveBytesRequest
import com.google.android.gms.auth.blockstore.StoreBytesData
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import kotlinx.coroutines.tasks.await

/** 依鍵保存內容的安全儲存；呼叫失敗時丟出系統的例外 */
internal interface CredentialEntryStore {

    /**
     * 這台裝置有沒有可用的 Google Play services；版本夠新但沒有 Block Store 的功能時也算可用，由其他呼叫丟出例外
     *
     * @return 沒有安裝、停用，或版本低於函式庫的最低要求時為 `false`
     */
    fun isAvailable(): Boolean

    /**
     * 備份到雲端時會不會端對端加密
     *
     * @return 沒有設定螢幕鎖定時為 `false`
     */
    suspend fun isBackupEndToEndEncrypted(): Boolean

    /**
     * 讀取一筆內容
     *
     * @param key 內容的鍵
     * @return 存過的內容；沒有存過時為 `null`
     */
    suspend fun read(key: String): ByteArray?

    /**
     * 存一筆內容，已經有時換成新的
     *
     * @param key 內容的鍵
     * @param bytes 要存的內容
     * @param isBackedUpToCloud 是否一起備份到雲端；`false` 時也會移除雲端上原本的副本
     */
    suspend fun write(
        key: String,
        bytes: ByteArray,
        isBackedUpToCloud: Boolean,
    )

    /**
     * 刪除一筆內容；沒有存過時不算失敗
     *
     * @param key 內容的鍵
     */
    suspend fun delete(key: String)
}

/**
 * 以 Google 的 Block Store 保存，由 Google Play services 存放在它自己的目錄
 *
 * @property context application context
 */
internal class BlockstoreCredentialEntryStore(private val context: Context) : CredentialEntryStore {

    /** 呼叫 Block Store 的物件 */
    private val client by lazy { Blockstore.getClient(context) }

    /**
     * Google Play services 能不能使用，不檢查有沒有 Block Store 的功能
     *
     * @return 沒有安裝、停用，或版本低於函式庫的最低要求時為 `false`
     */
    override fun isAvailable(): Boolean =
        GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(context) == ConnectionResult.SUCCESS

    /**
     * 備份到雲端時會不會端對端加密
     *
     * @return 沒有設定螢幕鎖定時為 `false`
     */
    override suspend fun isBackupEndToEndEncrypted(): Boolean = client.isEndToEndEncryptionAvailable.await()

    /**
     * 讀取一筆內容
     *
     * @param key 內容的鍵
     * @return 存過的內容；沒有存過時為 `null`
     */
    override suspend fun read(key: String): ByteArray? {
        val request = RetrieveBytesRequest.Builder().setKeys(listOf(key)).build()
        return client
            .retrieveBytes(request)
            .await()
            .blockstoreDataMap[key]
            ?.bytes
    }

    /**
     * 存一筆內容
     *
     * @param key 內容的鍵
     * @param bytes 要存的內容，和鍵合計的大小有上限
     * @param isBackedUpToCloud 是否一起備份到雲端
     */
    override suspend fun write(
        key: String,
        bytes: ByteArray,
        isBackedUpToCloud: Boolean,
    ) {
        val data = StoreBytesData
            .Builder()
            .setKey(key)
            .setBytes(bytes)
            .setShouldBackupToCloud(isBackedUpToCloud)
            .build()
        client.storeBytes(data).await()
    }

    /**
     * 刪除一筆內容
     *
     * @param key 內容的鍵
     */
    override suspend fun delete(key: String) {
        client.deleteBytes(DeleteBytesRequest.Builder().setKeys(listOf(key)).build()).await()
    }
}
