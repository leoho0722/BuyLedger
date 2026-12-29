package com.leoho.buyledger.testing

import android.app.Application
import android.content.Context
import androidx.test.runner.AndroidJUnitRunner
import com.leoho.buyledger.AppDependencies
import com.leoho.buyledger.BuyLedgerApplication

/** 以 [TestBuyLedgerApplication] 啟動受測 App 的行程 */
class BuyLedgerTestRunner : AndroidJUnitRunner() {

    /**
     * 建立行程的 [Application]
     *
     * @param classLoader 載入受測 App 與測試的類別
     * @param className manifest 宣告的類別，不使用
     * @param context 受測 App 的 context
     * @return [TestBuyLedgerApplication]
     */
    override fun newApplication(
        classLoader: ClassLoader?,
        className: String?,
        context: Context?,
    ): Application = super.newApplication(classLoader, TestBuyLedgerApplication::class.java.name, context)

    /** 先還原上次中斷的測試停用的輸入法，再執行測試 */
    override fun onStart() {
        DeviceInputMethods.recoverFromInterruptedTest()
        super.onStart()
    }
}

/**
 * 和正式的 App 做相同的事，但畫面使用測試自己的帳本
 *
 * 受測 App 和裝置上安裝的 App 是同一個，沒有替換時丟出錯誤，才不會開啟並改寫使用者的帳本
 */
class TestBuyLedgerApplication : BuyLedgerApplication() {

    /** 代替正式的物件；沒有執行中的 [TestProcess] 時為 `null` */
    @Volatile
    var replacedDependencies: AppDependencies? = null

    /**
     * 畫面使用的行程層級物件
     *
     * @throws IllegalStateException 測試還沒有以 [TestInstallation.start] 開始行程時
     */
    override val dependencies: AppDependencies
        get() = checkNotNull(replacedDependencies) { "開啟畫面之前要先以 TestInstallation.start 開始行程" }

    /** 正式組裝的物件，只供檢查行程啟動的測試讀取；不可以取用 `session`，它會開啟裝置上的帳本 */
    val productionDependencies: AppDependencies
        get() = super.dependencies
}
