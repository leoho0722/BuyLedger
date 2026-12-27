package com.leoho.buyledger.shared.capabilities

/** 平台啟動準備的結果，決定能不能顯示主內容 */
public sealed interface LaunchReadiness {

    /**
     * 準備中，還不能顯示帳本內容
     *
     * @property isUpdatingData 是否正在更新資料或執行使用者選的處置；`false` 代表還在判斷，通常很快，不必顯示任何內容
     */
    public data class Preparing(val isUpdatingData: Boolean) : LaunchReadiness

    /**
     * 不能顯示主內容，由使用者決定怎麼處理
     *
     * @property resolutions 可以選擇的處置，依畫面順序；空清單代表只能說明原因
     * @property explanation 原因與要顯示的內容，只有產生它的平台解讀；內容相同時字串也要相同
     * @property hasFailedResolution 上一次選的處置是否沒有做完
     * @property offersMigrationStatus 是否提供資料遷移狀態頁的入口
     * @property hidesContentWhileLocked App 鎖定時要先解鎖才能看到這個畫面；`false` 時不蓋鎖定畫面，只在執行處置前要求解鎖
     */
    public data class NeedsResolution(
        val resolutions: List<LaunchResolutionOption>,
        val explanation: String,
        val hasFailedResolution: Boolean,
        val offersMigrationStatus: Boolean,
        val hidesContentWhileLocked: Boolean,
    ) : LaunchReadiness

    /** 資料檔案已經處理好，關閉 App 再開啟後才能使用 */
    public data object RelaunchRequired : LaunchReadiness

    /**
     * 資料可以使用
     *
     * @property legacyData 舊版資料的狀態
     */
    public data class DataAvailable(val legacyData: LegacyDataState) : LaunchReadiness
}

/**
 * 不能顯示主內容時可以選擇的一個處置
 *
 * @property code 平台認得的代碼，執行時原樣交回
 * @property needsConfirmation 執行前要先讓使用者再確認一次
 * @property needsUnlock App 鎖定時要先解鎖才能執行
 */
public data class LaunchResolutionOption(
    val code: String,
    val needsConfirmation: Boolean,
    val needsUnlock: Boolean,
)
