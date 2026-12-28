package com.leoho.buyledger.ui.app

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.navigation.AppTab
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKTabBar
import io.github.leoho0722.leokit.components.LKTabBarItem

/**
 * 畫面底部的五個分頁
 *
 * @param selectedTab 目前的分頁
 * @param activeOrderCount 進行中的訂單筆數，顯示在訂單分頁上；0 或還不知道時不顯示
 * @param onSelect 使用者選了一個分頁
 * @param modifier 外部傳入的 modifier
 */
@Composable
fun AppTabBar(
    selectedTab: AppTab,
    activeOrderCount: Int,
    onSelect: (AppTab) -> Unit,
    modifier: Modifier = Modifier,
) {
    LKTabBar(
        items = AppTab.entries.map { tab ->
            LKTabBarItem(
                label = stringResource(tab.titleId),
                icon = tab.icon,
                value = tab.name,
                badge = if (tab == AppTab.ORDERS && activeOrderCount > 0) activeOrderCount.toString() else null,
            )
        },
        selectedValue = selectedTab.name,
        onSelect = { onSelect(AppTab.valueOf(it)) },
        modifier = modifier,
    )
}

/** 分頁的圖示，名稱已經寫在下方，不另外朗讀 */
private val AppTab.icon: ImageVector
    get() = when (this) {
        AppTab.DASHBOARD -> BLIcons.House
        AppTab.ORDERS -> BLIcons.ListBox
        AppTab.CAMPAIGNS -> BLIcons.Package
        AppTab.INSIGHTS -> BLIcons.BarChart
        AppTab.MORE -> BLIcons.MoreHorizontal
    }

/** 分頁列的預覽 */
@PreviewLightDark
@Composable
internal fun AppTabBarPreview() {
    LKTheme { AppTabBar(selectedTab = AppTab.DASHBOARD, activeOrderCount = 12, onSelect = {}) }
}
