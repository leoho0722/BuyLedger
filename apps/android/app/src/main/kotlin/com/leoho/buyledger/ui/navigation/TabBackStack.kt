package com.leoho.buyledger.ui.navigation

import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlinx.serialization.Serializable

/**
 * 返回堆疊的一層
 *
 * @param K 畫面的型別
 * @property id 在同一個分頁裡不重複的編號；同一個畫面開兩次時是兩層，各有自己的 Store
 * @property key 要顯示的畫面
 */
@Serializable
data class BackStackEntry<K>(val id: Long, val key: K)

/**
 * 可以保存的返回堆疊
 *
 * @param K 畫面的型別
 * @property nextId 下一層使用的編號
 * @property entries 由下而上的每一層
 */
@Serializable
data class BackStackSnapshot<K>(val nextId: Long, val entries: List<BackStackEntry<K>>)

/**
 * 一個分頁的返回堆疊，至少有一層；由 Coordinator 持有，畫面不直接修改
 *
 * 每個操作只寫入一次 [entries]，畫面不會看到改到一半的內容
 *
 * @param K 畫面的型別
 * @param root 分頁的第一個畫面
 * @param restored 之前保存的內容；最下層不是 [root] 時不使用
 */
@Stable
class TabBackStack<K : ScreenKey>(root: K, restored: BackStackSnapshot<K>?) {

    /** 一開始的內容 */
    private val initial = restored?.takeIf { it.entries.firstOrNull()?.key == root }
        ?: BackStackSnapshot(nextId = 1, entries = listOf(BackStackEntry(id = 0, key = root)))

    /** 下一層使用的編號；移除的編號不再使用，否則新的一層會拿到上一個畫面的 Store */
    private var nextId = initial.nextId

    /** 由下而上的每一層，每次修改都換成新的清單 */
    var entries: List<BackStackEntry<K>> by mutableStateOf(initial.entries)
        private set

    /** 最上層是不是表單、sheet 或對話框 */
    val isPresentingItem: Boolean
        get() = entries.last().key.presentation != ScreenPresentation.Screen

    /** 是否由表單佔滿視窗，這時不顯示分頁列；蓋在上面的 sheet 與對話框不影響 */
    val isShowingForm: Boolean
        get() = entries
            .map { it.key.presentation }
            .last { it == ScreenPresentation.Screen || it == ScreenPresentation.Form } == ScreenPresentation.Form

    /**
     * 在最上面加一層；最上層已經是相同的畫面時不做事，連點兩下才不會開啟兩次
     *
     * @param key 要顯示的畫面
     */
    fun push(key: K) {
        if (entries.last().key != key) entries += makeEntry(key)
    }

    /**
     * 移除最上面的一層，用於系統的返回操作；只剩第一個畫面時不做事
     *
     * 畫面、sheet 或對話框要關閉自己時使用 [remove]
     */
    fun pop() {
        if (entries.size > 1) entries = entries.dropLast(1)
    }

    /**
     * 讓一個畫面直接在第一個畫面之上，收掉其他的每一層
     *
     * 已經在這個位置時保留原本的那一層，它的 Store 與輸入中的內容不變
     *
     * @param key 要顯示的畫面
     */
    fun showAboveRoot(key: K) {
        entries = if (entries.getOrNull(1)?.key == key) {
            entries.take(2)
        } else {
            entries.take(1) + makeEntry(key)
        }
    }

    /** 只留下第一個畫面 */
    fun popToRoot() {
        entries = entries.take(1)
    }

    /**
     * 移除指定的一層，用於畫面、sheet 或對話框關閉自己；上面的每一層保留，已經不在或是第一個畫面時不做事
     *
     * 關閉的通知可能重複，也可能在已經移除之後才到，所以不可以用 [pop]：它會連下層的畫面一起移除
     *
     * @param entryId 要移除的那一層的編號
     */
    fun remove(entryId: Long) {
        removeAll { it.id == entryId }
    }

    /**
     * 移除符合條件的每一層，第一個畫面除外
     *
     * @param predicate 要移除時傳回 `true`
     */
    fun removeAll(predicate: (BackStackEntry<K>) -> Boolean) {
        entries = entries.take(1) + entries.drop(1).filterNot(predicate)
    }

    /**
     * 把最上層換成另一個畫面；只剩第一個畫面時不做事
     *
     * @param key 要顯示的畫面
     */
    fun replaceTop(key: K) {
        if (entries.size > 1) entries = entries.dropLast(1) + makeEntry(key)
    }

    /**
     * 取得要保存的內容
     *
     * @return 目前的每一層，不包含不能還原的畫面
     */
    fun snapshot(): BackStackSnapshot<K> = BackStackSnapshot(nextId, entries.filter { it.key.isPersistent })

    /**
     * 建立一層，並用掉一個編號
     *
     * @param key 要顯示的畫面
     * @return 還沒加入 [entries] 的一層
     */
    private fun makeEntry(key: K): BackStackEntry<K> = BackStackEntry(nextId, key).also { nextId += 1 }
}
