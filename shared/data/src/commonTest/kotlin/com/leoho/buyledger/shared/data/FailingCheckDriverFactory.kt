package com.leoho.buyledger.shared.data

/**
 * 只有開啟之後的完整性檢查會失敗的記憶體連線
 *
 * @property isDamaged 失敗時是否代表檔案毀損
 */
internal class FailingCheckDriverFactory(private val isDamaged: Boolean) :
    WrappingDriverFactory(
        base = memoryDriverFactory(),
        wrap = { driver -> FailingQueryDriver(driver).apply { failingSql = "PRAGMA quick_check" } },
    ) {

    /**
     * 判斷是否毀損
     *
     * @param error 開啟或讀取時丟出的例外
     * @return [isDamaged]
     */
    override fun indicatesDamage(error: Throwable) = isDamaged
}
