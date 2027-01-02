package com.leoho.buyledger.shared.capabilities

import com.leoho.buyledger.shared.coremodel.callPlatform
import kotlin.coroutines.cancellation.CancellationException

/** 刷新幣別清單快取的結果 */
public sealed interface CurrencyRefreshResult {

    /** 已重新取得清單並存回快取 */
    public data object Refreshed : CurrencyRefreshResult

    /** 快取還沒過期，沒有重新取得 */
    public data object StillFresh : CurrencyRefreshResult

    /**
     * 取得清單失敗，快取保留原本的內容
     *
     * @property failure 失敗的類別
     */
    public data class NetworkFailed(val failure: NetworkFailure) : CurrencyRefreshResult

    /** 服務回傳空清單，快取保留原本的內容 */
    public data object EmptyResponse : CurrencyRefreshResult

    /** 快取讀取或寫入失敗 */
    public data object StorageFailed : CurrencyRefreshResult
}

/** 平台提供支援幣別清單的能力；快取與過期判斷由平台處理 */
public interface CurrencyCatalogProvider {

    /**
     * 讀取快取的幣別清單
     *
     * 不論快取是否過期都回傳，也不向服務要求新的內容
     *
     * @return 依代碼排序的幣別代碼；沒有快取或讀取失敗時是空清單，失敗由實作記錄
     */
    public suspend fun cachedCodes(): List<String>

    /**
     * 快取過期或不存在時重新取得清單
     *
     * @param maxAgeSeconds 快取超過幾秒視為過期
     * @return 刷新的結果
     */
    public suspend fun refreshIfStale(maxAgeSeconds: Long): CurrencyRefreshResult
}

/**
 * 讀取快取的幣別清單，平台丟出錯誤時當成沒有快取
 *
 * @return 依代碼排序的幣別代碼；沒有快取或讀取失敗時是空清單
 * @throws CancellationException 呼叫端被取消時
 */
public suspend fun CurrencyCatalogProvider.cachedCodesOrEmpty(): List<String> =
    callPlatform(onFailure = { emptyList() }) { cachedCodes() }

/**
 * 快取過期時重新取得清單，平台丟出的錯誤也轉成失敗結果
 *
 * @param maxAgeSeconds 快取超過幾秒視為過期
 * @return 刷新的結果
 * @throws CancellationException 呼叫端被取消時
 */
public suspend fun CurrencyCatalogProvider.refreshIfStaleOrFailure(maxAgeSeconds: Long): CurrencyRefreshResult =
    callPlatform<CurrencyRefreshResult>(
        onFailure = { CurrencyRefreshResult.NetworkFailed(NetworkFailure.Unclassified) },
    ) {
        refreshIfStale(maxAgeSeconds)
    }
