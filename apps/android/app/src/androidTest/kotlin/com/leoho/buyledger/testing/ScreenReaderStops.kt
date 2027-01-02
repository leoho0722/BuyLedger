package com.leoho.buyledger.testing

import android.view.accessibility.AccessibilityNodeInfo
import androidx.test.platform.app.InstrumentationRegistry

/**
 * 使用中的視窗裡，TalkBack 會停留的每個元素
 *
 * 被其他元素完全蓋住的內容不在無障礙樹裡，所以不會出現
 *
 * @return 每個元素朗讀的名稱，沒有自己的說明或文字時由裡面的內容組成
 */
internal fun screenReaderStops(): List<String> = activeWindowNodes().filter { it.isStop }.map { it.spokenName }

/**
 * 有文字或說明，但 TalkBack 不會停留的元素
 *
 * 這些內容會由更外層沒有名稱的容器朗讀，順序也和畫面不同；屬於某個停留點的內容，以及進入清單時才朗讀的清單名稱不算
 *
 * @return 每個元素的說明或文字；全部讀得到時是空的
 */
internal fun contentWithoutScreenReaderStop(): List<String> =
    activeWindowNodes { !it.isStop }.filter { !it.isStop && it.collectionInfo == null }.mapNotNull { it.content }

/** 是不是 TalkBack 會停留的元素 */
private val AccessibilityNodeInfo.isStop: Boolean
    get() = isScreenReaderFocusable || isClickable || isFocusable

/** 元素自己的說明或文字；沒有時為 `null` */
private val AccessibilityNodeInfo.content: String?
    get() = listOfNotNull(contentDescription, text, stateDescription).firstOrNull { it.isNotEmpty() }?.toString()

/** 朗讀的名稱；沒有自己的說明或文字時，依序接上裡面不是停留點的內容 */
private val AccessibilityNodeInfo.spokenName: String
    get() = content ?: (0 until childCount)
        .mapNotNull { getChild(it) }
        .filter { !it.isStop }
        .map { it.spokenName }
        .filter { it.isNotEmpty() }
        .joinToString()

/**
 * 使用中的視窗裡的元素，外層排在內容之前
 *
 * @param entersChildren 是否繼續列出一個元素裡面的內容
 * @return 看得到的元素
 */
private fun activeWindowNodes(
    entersChildren: (AccessibilityNodeInfo) -> Boolean = { true },
): List<AccessibilityNodeInfo> {
    val automation = InstrumentationRegistry.getInstrumentation().uiAutomation
    // Compose 只在有無障礙服務時通知內容改變，捲動後讀到的可能是之前留下的元素；重新設定會清掉它們
    automation.serviceInfo = automation.serviceInfo
    val root = automation.rootInActiveWindow
    return checkNotNull(root) { "讀不到使用中的視窗" }.withDescendants(entersChildren)
}

/**
 * 這個元素與裡面的內容
 *
 * @receiver 最外層的元素
 * @param entersChildren 是否繼續列出一個元素裡面的內容
 * @return 外層排在內容之前
 */
private fun AccessibilityNodeInfo.withDescendants(
    entersChildren: (AccessibilityNodeInfo) -> Boolean,
): List<AccessibilityNodeInfo> {
    if (!entersChildren(this)) return listOf(this)
    val children = (0 until childCount).mapNotNull { getChild(it) }
    return listOf(this) + children.flatMap { it.withDescendants(entersChildren) }
}
