package com.leoho.buyledger.ui.app

import androidx.lifecycle.ViewModelProvider
import com.leoho.buyledger.R
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.ui.navigation.AppCoordinator
import com.leoho.buyledger.ui.navigation.AppCoordinatorViewModel
import com.leoho.buyledger.ui.navigation.AppScreenKey
import com.leoho.buyledger.ui.navigation.AppTab

/** 正式畫面目前使用的導覽，測試以它直接開啟畫面；只能用在 `MainActivity`，不可以在主執行緒讀取 */
val ScreenDriver.coordinator: AppCoordinator
    get() {
        val activity = activity
        return onMain { ViewModelProvider(activity)[AppCoordinatorViewModel::class].coordinator }
    }

/**
 * 等總覽出現，再到更多分頁開啟客戶名單
 *
 * @receiver 開著正式 App 的畫面
 */
fun ScreenDriver.showCustomers() {
    waitForText(R.string.dashboard_overview_title_overview)
    val current = coordinator
    onMain {
        current.select(AppTab.MORE)
        current.more.open(AppScreenKey.Customers)
    }
    // 其他畫面也可能列出客戶名稱，先確認已經換成客戶名單
    waitForText(R.string.settings_more_label_customers)
}
