package com.leoho.buyledger.ui.navigation

import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlinx.serialization.Serializable

/**
 * 可以保存的分頁與返回堆疊
 *
 * @param K 畫面的型別
 * @property selectedTabId 目前的分頁
 * @property backStacks 每個分頁的返回堆疊
 */
@Serializable
data class TabNavigationSnapshot<K>(val selectedTabId: String, val backStacks: Map<String, BackStackSnapshot<K>>)

/**
 * 返回堆疊的一層所在的位置；編號只在同一個分頁裡不重複，所以要和分頁一起使用
 *
 * @property tabId 分頁的識別碼
 * @property entryId 在分頁的返回堆疊裡的編號
 */
internal data class EntryLocation(val tabId: String, val entryId: Long)

/**
 * 目前的分頁，以及每個分頁各自的返回堆疊；切換分頁不會改變其他分頁
 *
 * @param K 畫面的型別
 * @param roots 每個分頁的識別碼與第一個畫面，依顯示的順序；至少要有一個
 * @param restored 之前保存的內容；沒有時每個分頁都在第一個畫面
 * @throws NoSuchElementException 沒有任何分頁時
 */
@Stable
class TabNavigation<K : ScreenKey>(roots: Map<String, K>, restored: TabNavigationSnapshot<K>?) {

    /** 每個分頁的返回堆疊，依顯示的順序 */
    val backStacks: Map<String, TabBackStack<K>> = roots.mapValues { (tabId, root) ->
        TabBackStack(root, restored?.backStacks?.get(tabId))
    }

    /** 目前的分頁 */
    var selectedTabId: String by mutableStateOf(
        restored?.selectedTabId?.takeIf { it in roots } ?: roots.keys.first(),
    )
        private set

    /** 目前分頁的返回堆疊 */
    val selectedBackStack: TabBackStack<K>
        get() = backStacks.getValue(selectedTabId)

    /**
     * 切換分頁
     *
     * @param tabId 要顯示的分頁
     * @throws IllegalArgumentException 沒有這個分頁時
     */
    fun selectTab(tabId: String) {
        require(tabId in backStacks) { "沒有這個分頁：$tabId" }
        selectedTabId = tabId
    }

    /**
     * 移除指定的一層，由畫面關閉自己時使用；是第一個畫面，或已經移除時不做事
     *
     * 編號只在同一個分頁裡不重複，切換分頁的動畫途中也可能按到上一個分頁的返回鍵，所以連同畫面一起比對
     *
     * @param entry 要移除的那一層
     */
    fun remove(entry: BackStackEntry<K>) {
        backStacks.values.find { entry in it.entries }?.remove(entry.id)
    }

    /**
     * 移除指定的一層，不受目前顯示哪一個分頁影響；是第一個畫面，或已經移除時不做事
     *
     * @param location 要移除的那一層
     */
    internal fun remove(location: EntryLocation) {
        backStacks[location.tabId]?.remove(location.entryId)
    }

    /**
     * 取得要保存的內容
     *
     * @return 目前的分頁與每個返回堆疊
     */
    fun snapshot(): TabNavigationSnapshot<K> =
        TabNavigationSnapshot(selectedTabId, backStacks.mapValues { it.value.snapshot() })
}
