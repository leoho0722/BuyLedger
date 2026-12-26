package com.leoho.buyledger.shared.data

/**
 * 標示建立帳本連線、寫入器、repository、帳本查詢與 Store 執行環境的入口；只有負責組裝的 `:bridge` 可以 opt in
 *
 * 另外建立的寫入器不和原本那一個排隊，也不經過它的寫回掛勾與排他區段。只有這種多建一份就會出錯的入口才標；
 * 照片檔、讀取函式與檢查資料庫的入口只持有傳入的連線，不標
 */
@RequiresOptIn(message = "帳本的物件由 :bridge 建立一份，其他模組以參數接收")
@Retention(AnnotationRetention.BINARY)
@Target(AnnotationTarget.FUNCTION, AnnotationTarget.CONSTRUCTOR)
public annotation class LedgerAssemblyApi
