package com.leoho.buyledger

import android.os.Bundle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.appcompat.app.AppCompatActivity
import androidx.lifecycle.createSavedStateHandle
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import com.leoho.buyledger.ui.app.BuyLedgerApp
import com.leoho.buyledger.ui.navigation.AppCoordinatorViewModel
import com.leoho.buyledger.ui.navigation.makeRootStoreFactories
import io.github.leoho0722.leokit.LKTheme

/** App 唯一的 Activity；繼承 [AppCompatActivity]，Android 12 才能使用個別 App 語言 */
class MainActivity : AppCompatActivity() {

    /** 整個行程共用的物件；備份或還原期間，系統建立的行程使用基底的 `Application`，沒有這些物件時為 `null` */
    private val dependencies: AppDependencies?
        get() = (application as? BuyLedgerApplication)?.dependencies

    /** 持有導覽的 ViewModel，旋轉後沿用同一個；建立它也會建立 App 層級的 Store */
    private val coordinatorModel: AppCoordinatorViewModel by viewModels {
        viewModelFactory {
            initializer {
                val dependencies = checkNotNull(dependencies)
                AppCoordinatorViewModel(
                    session = dependencies.session,
                    rootStores = makeRootStoreFactories(dependencies.environment),
                    savedStateHandle = createSavedStateHandle(),
                )
            }
        }
    }

    /**
     * 登記自己並顯示套用 LeoKit 主題的畫面；備份或還原期間不能使用 App，立刻結束
     *
     * @param savedInstanceState 系統保存的狀態，第一次建立時為 `null`
     */
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val dependencies = dependencies
        if (dependencies == null) {
            // 不自己終止行程：那會中斷備份，或留下只還原一部分的檔案。系統做完之後會終止它，再開啟就是正常的行程
            finish()
            return
        }
        enableEdgeToEdge()
        dependencies.activityBridge.attach(this, isRecreated = savedInstanceState != null)
        val coordinator = coordinatorModel.coordinator
        setContent {
            LKTheme { BuyLedgerApp(dependencies, coordinator) }
        }
    }

    /** 放開自己；等待中的要求在重建後接到新的 Activity，真正結束時取消 */
    override fun onDestroy() {
        dependencies?.activityBridge?.detach(this)
        super.onDestroy()
    }
}
