package com.leoho.buyledger.ui.navigation

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import androidx.lifecycle.viewmodel.compose.rememberViewModelStoreProvider
import androidx.lifecycle.viewmodel.navigation3.rememberViewModelStoreNavEntryDecorator
import androidx.navigation3.runtime.NavEntry
import androidx.navigation3.runtime.metadata
import androidx.navigation3.runtime.rememberDecoratedNavEntries
import androidx.navigation3.runtime.rememberSaveableStateHolderNavEntryDecorator
import androidx.navigation3.scene.SceneStrategy
import androidx.navigation3.scene.SinglePaneSceneStrategy
import androidx.navigation3.ui.NavDisplay

/**
 * 顯示目前分頁的返回堆疊；系統的返回操作移除最上層，sheet 與對話框關閉時移除自己那一層
 *
 * 表單例外，由它自己決定怎麼關閉；一般畫面、sheet 與對話框也可以用 [OnDismissRequest] 自己處理
 *
 * 每一層有自己的 `ViewModelStoreOwner`：從返回堆疊移除時才清除，旋轉、切換分頁與暫時不顯示時都保留
 *
 * @param K 畫面的型別
 * @param navigation 分頁與返回堆疊
 * @param isContentVisible 是否顯示內容；被其他畫面蓋住時傳 `false`，不可以改成不呼叫這個函式，否則每一層的 Store 都會關閉
 * @param modifier 外部傳入的 modifier
 * @param content 顯示一層的內容；收到整個 entry，關閉時才能指定自己這一層
 */
@Composable
fun <K : ScreenKey> TabbedNavDisplay(
    navigation: TabNavigation<K>,
    isContentVisible: Boolean,
    modifier: Modifier = Modifier,
    content: @Composable (BackStackEntry<K>) -> Unit,
) {
    val currentContent by rememberUpdatedState(content)
    // entry 只在返回堆疊改變時重建，所以傳入的內容要經過會更新的狀態讀取
    val entryContent = remember {
        @Composable { entry: BackStackEntry<K> ->
            if (entry.key.presentation == ScreenPresentation.Form) IgnoreFormDismissal(entry.key)
            currentContent(entry)
        }
    }
    // 沒有顯示的分頁也要每次裝飾：少了它，那個分頁的每一層會被當成已經移除，Store 跟著關閉
    val entriesByTab = navigation.backStacks.mapValues { (tabId, backStack) ->
        key(tabId) { rememberTabEntries(tabId, backStack.entries, entryContent) }
    }
    val sceneStrategies = remember(navigation) {
        listOf<SceneStrategy<BackStackEntry<K>>>(
            OverlaySceneStrategy(removeEntry = { navigation.remove(it) }),
            SinglePaneSceneStrategy(),
        )
    }
    if (isContentVisible) {
        NavDisplay(
            entries = entriesByTab.getValue(navigation.selectedTabId),
            modifier = modifier,
            sceneStrategies = sceneStrategies,
            onBack = { navigation.selectedBackStack.pop() },
        )
    }
}

/**
 * 把一個分頁的返回堆疊轉成 Navigation 3 的 entry，並裝上這個分頁自己的狀態與 ViewModel 保存處
 *
 * @param K 畫面的型別
 * @param tabId 分頁的識別碼
 * @param backStack 由下而上的每一層
 * @param content 一層的內容
 * @return 由下而上的 entry
 */
@Composable
private fun <K : ScreenKey> rememberTabEntries(
    tabId: String,
    backStack: List<BackStackEntry<K>>,
    content: @Composable (BackStackEntry<K>) -> Unit,
): List<NavEntry<BackStackEntry<K>>> = rememberDecoratedNavEntries(
    backStack = backStack,
    entryDecorators = listOf(
        rememberSaveableStateHolderNavEntryDecorator(),
        // 名稱固定，Activity 重建之後才找得到原本的 ViewModel
        rememberViewModelStoreNavEntryDecorator(rememberViewModelStoreProvider(key = "TabbedNavDisplay:$tabId")),
    ),
    entryProvider = { entry ->
        NavEntry(
            key = entry,
            // 兩個分頁可能有相同的畫面，加上分頁才不會重複
            contentKey = "$tabId/${entry.id}",
            metadata = metadata {
                put(PresentationKey, entry.key.presentation)
                put(EntryLocationKey, EntryLocation(tabId, entry.id))
            },
            content = content,
        )
    },
)
