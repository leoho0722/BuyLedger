package com.leoho.buyledger.ui.navigation

import androidx.annotation.StringRes
import androidx.navigation3.runtime.NavMetadataKey

/**
 * 返回堆疊上的一個畫面，帶著建立這個畫面需要的參數
 *
 * 實作要可以序列化：行程終止後以它重建畫面
 */
interface ScreenKey {

    /** 顯示的方式；以沒有儲存位置的屬性實作，才不會寫進保存的狀態 */
    val presentation: ScreenPresentation

    /** 要不要寫進系統保存的狀態；內容只在記憶體的畫面在行程終止後不還原 */
    val isPersistent: Boolean
        get() = true
}

/** 畫面的顯示方式；表單、sheet 與對話框也是返回堆疊的一層，和一般畫面一樣有自己的 Store */
sealed interface ScreenPresentation {

    /** 佔滿分頁列以外的區域 */
    data object Screen : ScreenPresentation

    /** 佔滿整個視窗並蓋住分頁列；算是正在呈現，寫入失敗的通知要等它關閉。要用 [OnDismissRequest] 處理關閉要求 */
    data object Form : ScreenPresentation

    /**
     * 從底部出現的 sheet，下層的畫面仍看得到
     *
     * @property titleId 標題的字串資源
     */
    data class Sheet(@StringRes val titleId: Int) : ScreenPresentation

    /** 對話框，內容自己畫出背景；給有自己的 Store 的對話框使用，目前沒有畫面使用 */
    data object Dialog : ScreenPresentation
}

/** 顯示的方式在 `NavEntry` 裡的名稱，由 [OverlaySceneStrategy] 讀取 */
internal object PresentationKey : NavMetadataKey<ScreenPresentation>

/** 那一層的位置在 `NavEntry` 裡的名稱，由 [OverlaySceneStrategy] 讀取，關閉 sheet 或對話框時使用 */
internal object EntryLocationKey : NavMetadataKey<EntryLocation>
