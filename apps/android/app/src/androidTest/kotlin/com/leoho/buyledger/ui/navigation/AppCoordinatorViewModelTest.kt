package com.leoho.buyledger.ui.navigation

import android.os.Bundle
import android.os.Parcel
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleRegistry
import androidx.lifecycle.SAVED_STATE_REGISTRY_OWNER_KEY
import androidx.lifecycle.SavedStateHandle
import androidx.lifecycle.VIEW_MODEL_STORE_OWNER_KEY
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.ViewModelStore
import androidx.lifecycle.ViewModelStoreOwner
import androidx.lifecycle.createSavedStateHandle
import androidx.lifecycle.enableSavedStateHandles
import androidx.lifecycle.viewmodel.CreationExtras
import androidx.lifecycle.viewmodel.MutableCreationExtras
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import androidx.savedstate.SavedStateRegistry
import androidx.savedstate.SavedStateRegistryController
import androidx.savedstate.SavedStateRegistryOwner
import androidx.savedstate.serialization.encodeToSavedState
import androidx.test.platform.app.InstrumentationRegistry
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.TestProcess
import com.leoho.buyledger.testing.withMockPlatform
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse

/** 測試行程終止後，以系統保存的 `Bundle` 還原返回堆疊；旋轉時保留 ViewModel，不會走到這裡 */
class AppCoordinatorViewModelTest {

    /** 測試的工具 */
    private val instrumentation = InstrumentationRegistry.getInstrumentation()

    /** 和裝置上的 App 隔離的安裝 */
    private val installation = TestInstallation("AppCoordinatorViewModelTest")

    /** 提供 App 層級 Store 的行程 */
    private val process: TestProcess = installation.start(overrides = { withMockPlatform() })

    /** 建立過的每個 Activity 的替身 */
    private val owners = mutableListOf<SavedStateOwner>()

    /** 記錄的每一個不能處理的情況 */
    private val warnings = mutableListOf<String>()

    /** 清除 ViewModel 並刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        onMain { owners.forEach { it.viewModelStore.clear() } }
        installation.delete()
    }

    // spectra-scenario: android-app / Process restoration
    /** 驗證經過 `Bundle` 還原的分頁、返回堆疊與下一個編號，和行程終止之前相同；內容只在記憶體的畫面不還原 */
    @Test
    fun init_行程終止後還原_分頁與返回堆疊相同() {
        // Given
        val (saved, bundle) = onMain {
            val owner = makeOwner(restored = null)
            val coordinator = owner.makeCoordinatorModel().coordinator
            openedKeys.forEach { (tab, keys) ->
                val backStack = coordinator.navigation.backStacks.getValue(tab.name)
                // 移除過一層，下一個編號才會和層數不同
                backStack.push(keys.first())
                backStack.pop()
                keys.forEach(backStack::push)
            }
            coordinator.navigation.backStacks
                .getValue(AppTab.ORDERS.name)
                .push(AppScreenKey.AISummary(requestId = 1))
            coordinator.select(AppTab.MORE)
            coordinator.navigation.snapshot() to owner.save()
        }

        // When
        val restored = onMain {
            makeOwner(bundle)
                .makeCoordinatorModel()
                .coordinator.navigation
                .snapshot()
        }

        // Then
        assertEquals(saved, restored)
        assertEquals(AppTab.MORE.name, restored.selectedTabId)
        assertEquals(
            AppTab.entries.associate { it.name to listOf(it.root) + openedKeys[it].orEmpty() },
            restored.backStacks.mapValues { (_, stack) -> stack.entries.map { it.key } },
        )
        assertEquals(emptyList(), warnings)
    }

    /** 驗證保存的畫面已經不存在時從第一個畫面開始，記錄一次而且不含保存的內容 */
    @Test
    fun init_保存的畫面已經不存在_從第一個畫面開始並記錄() {
        // Given
        val bundle = onMain {
            makeOwner(restored = null).run {
                makeModel { OutdatedViewModel(createSavedStateHandle()) }
                save()
            }
        }

        // When
        val restored = onMain {
            makeOwner(bundle)
                .makeCoordinatorModel()
                .coordinator.navigation
                .snapshot()
        }

        // Then
        val roots = AppTab.entries.associate { it.name to it.root }
        assertEquals(TabNavigation(roots, restored = null).snapshot(), restored)
        assertEquals(1, warnings.size)
        assertFalse(CUSTOMER_NAME in warnings.single(), "記錄了保存的內容：$warnings")
    }

    /**
     * 建立一個 Activity 的替身，測試結束時清除
     *
     * @param restored 系統保存的狀態；第一次開啟時為 `null`
     * @return 還沒有 ViewModel 的替身
     */
    private fun makeOwner(restored: Bundle?): SavedStateOwner = SavedStateOwner(restored).also { owners += it }

    /**
     * 以和 `MainActivity` 相同的方式建立受測的 ViewModel
     *
     * @receiver 保存 ViewModel 的替身
     * @return 使用這次還原的狀態的 ViewModel
     */
    private fun SavedStateOwner.makeCoordinatorModel(): AppCoordinatorViewModel = makeModel {
        AppCoordinatorViewModel(
            session = process.dependencies.session,
            rootStores = makeRootStoreFactories(process.dependencies.environment),
            savedStateHandle = createSavedStateHandle(),
            logWarning = warnings::add,
        )
    }

    /**
     * 在主執行緒執行
     *
     * @param T 結果的型別
     * @param block 要執行的工作
     * @return [block] 的結果
     */
    private fun <T> onMain(block: () -> T): T {
        var result: Result<T>? = null
        // 直接在主執行緒丟出例外會結束整個測試行程
        instrumentation.runOnMainSync { result = runCatching(block) }
        return checkNotNull(result).getOrThrow()
    }

    /**
     * Activity 保存與還原狀態的部分；沒有畫面，在主執行緒使用
     *
     * @param restored 系統保存的狀態；第一次開啟時為 `null`
     */
    private class SavedStateOwner(restored: Bundle?) :
        SavedStateRegistryOwner,
        ViewModelStoreOwner {

        /** 生命週期，停在還沒建立完成的階段 */
        override val lifecycle: Lifecycle = LifecycleRegistry(this)

        /** ViewModel 的保存處 */
        override val viewModelStore = ViewModelStore()

        /** 保存與還原狀態 */
        private val controller = SavedStateRegistryController.create(this)

        /** 每個元件保存的狀態 */
        override val savedStateRegistry: SavedStateRegistry
            get() = controller.savedStateRegistry

        init {
            controller.performRestore(restored)
            enableSavedStateHandles()
        }

        /**
         * 取得 ViewModel，沒有時建立；不同型別的 ViewModel 使用相同的名稱，才讀得到對方保存的內容
         *
         * @param VM ViewModel 的型別
         * @param make 建立 ViewModel
         * @return 保存在 [viewModelStore] 的 ViewModel
         */
        inline fun <reified VM : ViewModel> makeModel(noinline make: CreationExtras.() -> VM): VM {
            val extras = MutableCreationExtras()
            extras[SAVED_STATE_REGISTRY_OWNER_KEY] = this
            extras[VIEW_MODEL_STORE_OWNER_KEY] = this
            val factory = viewModelFactory { initializer(make) }
            return ViewModelProvider.create(viewModelStore, factory, extras)["coordinator", VM::class]
        }

        /**
         * 保存全部狀態；經過位元組，和系統交給下一個行程的內容相同
         *
         * @return 新的行程收到的狀態
         */
        fun save(): Bundle {
            val saved = Bundle().also(controller::performSave)
            val bytes = Parcel.obtain().use { parcel ->
                parcel.writeBundle(saved)
                parcel.marshall()
            }
            return Parcel.obtain().use { parcel ->
                parcel.unmarshall(bytes, 0, bytes.size)
                parcel.setDataPosition(0)
                checkNotNull(parcel.readBundle(javaClass.classLoader))
            }
        }

        /**
         * 使用之後放回系統的集區
         *
         * @receiver 剛取得的 [Parcel]
         * @param T 結果的型別
         * @param block 要執行的工作
         * @return [block] 的結果
         */
        private fun <T> Parcel.use(block: (Parcel) -> T): T = try {
            block(this)
        } finally {
            recycle()
        }
    }

    /**
     * 之前版本的 App，以相同的名稱保存現在已經移除的畫面
     *
     * @param savedStateHandle 系統保存的狀態
     */
    private class OutdatedViewModel(savedStateHandle: SavedStateHandle) : ViewModel() {

        init {
            val entry = BackStackEntry<RemovedScreenKey>(id = 0, key = RemovedScreenKey.CustomerDetail(CUSTOMER_NAME))
            val snapshot = TabNavigationSnapshot(
                selectedTabId = AppTab.MORE.name,
                backStacks = mapOf(AppTab.MORE.name to BackStackSnapshot(nextId = 1, entries = listOf(entry))),
            )
            savedStateHandle.setSavedStateProvider("navigation") {
                encodeToSavedState(TabNavigationSnapshot.serializer(RemovedScreenKey.serializer()), snapshot)
            }
        }
    }

    /** 現在的 App 沒有的畫面 */
    @Serializable
    private sealed interface RemovedScreenKey {

        /**
         * 客戶明細；例外的訊息會包含這個名稱，才看得出有沒有記錄訊息
         *
         * @property name 客戶名稱
         */
        @Serializable
        @SerialName(CUSTOMER_NAME)
        data class CustomerDetail(val name: String) : RemovedScreenKey
    }

    /** 測試共用的內容 */
    private companion object {

        /** 不可以出現在記錄裡的客戶名稱 */
        const val CUSTOMER_NAME = "王小明"

        /** 行程終止之前，每個分頁在第一個畫面之上的畫面 */
        val openedKeys: Map<AppTab, List<AppScreenKey>> = mapOf(
            AppTab.ORDERS to listOf(
                AppScreenKey.OrderDetail("BL-2604-018"),
                AppScreenKey.OrderForm(OrderFormOpening.Merge("BL-1", "BL-2", keptPhotoHashes = listOf("hash"))),
            ),
            AppTab.CAMPAIGNS to listOf(
                AppScreenKey.CampaignDetail("東京五月團"),
                AppScreenKey.CampaignForm(campaignId = null),
            ),
            AppTab.MORE to listOf(AppScreenKey.Customers),
        )
    }
}
