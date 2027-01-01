package com.leoho.buyledger.ui.navigation

import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.lifecycle.SavedStateHandle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.leoho.buyledger.shared.presentation.orderlist.OrderListIntent
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestContentHost
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.TestProcess
import com.leoho.buyledger.testing.withMockPlatform
import org.junit.Rule
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試 Activity 結束時，根畫面的 Store 什麼時候關閉 */
class AppCoordinatorLifetimeTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 和裝置上的 App 隔離的安裝 */
    private val installation = TestInstallation("AppCoordinatorLifetimeTest")

    /** 導覽使用的行程 */
    private val process: TestProcess = installation.start(overrides = { withMockPlatform() })

    /** 顯示測試畫面的 Activity */
    private var openedHost: TestContentHost? = null

    /** 開啟過的畫面 */
    private var openedScreen: ScreenDriver? = null

    /** 關閉畫面並刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        openedScreen?.close()
        openedHost?.close()
        installation.delete()
    }

    // spectra-scenario: android-app / Leaving a screen with an output that was not taken
    /** 驗證 Activity 結束時，顯示中的畫面還沒取走的輸出仍能交給根畫面的 Store，之後它才關閉 */
    @Test
    fun close_顯示中的畫面還有沒取走的輸出_先交給根畫面再關閉() {
        assertDeliversOutputWhenActivityEnds()
    }

    // spectra-scenario: android-app / Closing the app while a form is open
    /** 驗證開著表單時 Activity 結束，表單的 Store 先關閉並處理輸出一次，根畫面的 Store 之後才關閉 */
    @Test
    fun close_開著的表單還有沒取走的輸出_先交給根畫面再關閉() {
        assertDeliversOutputWhenActivityEnds(TestScreenKey("表單", ScreenPresentation.Form))
    }

    /**
     * 讓最上層的畫面送出輸出之後結束 Activity，確認每一層的 Store 各關閉一次、輸出處理一次，而且根畫面的 Store 最後才關閉
     *
     * @param keys 第一個畫面之上，由下而上的畫面
     */
    private fun assertDeliversOutputWhenActivityEnds(vararg keys: TestScreenKey) {
        // Given
        process.openLedger()
        var coordinator: AppCoordinator? = null
        val host = TestNavigationHost(process.storeRuntime, mapOf("first" to TestScreenKey("首頁"))) { value ->
            coordinator?.rootStores?.orderList?.send(OrderListIntent.SearchTextChanged(value))
        }
        val contentHost = TestContentHost {
            // 和 `MainActivity` 相同，導覽比每一層畫面早建立，也早清除
            coordinator = viewModel {
                AppCoordinatorViewModel(
                    session = process.dependencies.session,
                    rootStores = makeRootStoreFactories(process.dependencies.environment),
                    savedStateHandle = SavedStateHandle(),
                )
            }.coordinator
            host.Content()
        }.also { openedHost = it }
        val screen = contentHost.launch(composeRule).also { openedScreen = it }
        host.push(screen, *keys)
        screen.waitUntil { coordinator?.rootStores != null }
        val orderList = screen.onMain { checkNotNull(coordinator?.rootStores).orderList }
        screen.moveToBackground()
        screen.onMain {
            host.screens
                .last()
                .store
                .send(TestScreenIntent.OutputRequested("王小明"))
        }
        val handledBeforeClosing = screen.onMain { host.handledOutputs.toList() }

        // When
        screen.close()
        screen.waitUntil { coordinator?.rootStores == null && host.screens.all { it.closedCount > 0 } }
        val closedCounts = screen.onMain { host.screens.map { it.closedCount } }

        // Then
        assertEquals(emptyList(), handledBeforeClosing)
        assertEquals(
            listOf(HandledOutput("王小明", isStoreClosed = true)),
            screen.onMain { host.handledOutputs.toList() },
        )
        assertEquals(List(keys.size + 1) { 1 }, closedCounts)
        assertEquals("王小明", screen.onMain { orderList.state.value.searchText })
        screen.onMain { orderList.send(OrderListIntent.SearchTextChanged("關閉之後")) }
        assertEquals("王小明", screen.onMain { orderList.state.value.searchText }, "根畫面的 Store 沒有關閉")
    }
}
