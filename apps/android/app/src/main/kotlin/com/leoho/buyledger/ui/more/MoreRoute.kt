package com.leoho.buyledger.ui.more

import androidx.compose.runtime.Composable
import com.leoho.buyledger.ui.navigation.MoreCoordinator

/**
 * 更多分頁的入口清單；沒有要讀取的資料，所以沒有 Store
 *
 * @param coordinator 更多分頁的導覽
 */
@Composable
fun MoreRoute(coordinator: MoreCoordinator) {
    MoreScreen(onOpen = coordinator::open)
}
