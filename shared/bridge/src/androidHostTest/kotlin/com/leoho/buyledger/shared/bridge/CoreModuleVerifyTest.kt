package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.coremodel.IdGenerator
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.CampaignRepository
import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.DriverFactory
import com.leoho.buyledger.shared.data.LedgerWriter
import com.leoho.buyledger.shared.data.LookupRepository
import com.leoho.buyledger.shared.data.OrderRepository
import kotlin.test.Test
import kotlin.time.Clock
import kotlinx.coroutines.CoroutineDispatcher
import org.koin.core.annotation.KoinExperimentalAPI
import org.koin.dsl.module
import org.koin.test.verify.definition
import org.koin.test.verify.injectedParameters
import org.koin.test.verify.verify

/** 檢查共用模組的依賴沒有漏註冊 */
class CoreModuleVerifyTest {

    // spectra-scenario: kmp-shared-module / A binding is removed
    /** 驗證對外提供的每個型別都有註冊；`verify()` 只檢查建構子參數，所以用 `ExposedTypes` 列出這些型別 */
    @OptIn(KoinExperimentalAPI::class)
    @Test
    fun verify_共用模組_對外提供的型別都有註冊() {
        // Given
        val module = module {
            includes(sharedModules(makeConfiguration()))
            single { ExposedTypes(get(), get(), get(), get(), get(), get(), get()) }
        }

        // When / Then
        module.verify(
            // `DriverFactory` 與 `NameCollator` 由各平台的模組註冊，執行緒由定義直接傳入，都不在共用模組裡
            injections = injectedParameters(
                definition<DatabaseHandle>(DriverFactory::class, CoroutineDispatcher::class),
                definition<LookupRepository>(NameCollator::class),
            ),
        )
    }

    /**
     * 容器對外提供的型別，新增取用函式時一併加入
     *
     * @property clock 時鐘
     * @property idGenerator 識別碼產生器
     * @property databaseHandle 共用資料庫的連線
     * @property ledgerWriter 帳本寫入的唯一入口
     * @property orderRepository 訂單的讀寫
     * @property campaignRepository 開團的讀寫
     * @property lookupRepository 主檔的讀寫
     */
    @Suppress("unused")
    private class ExposedTypes(
        val clock: Clock,
        val idGenerator: IdGenerator,
        val databaseHandle: DatabaseHandle,
        val ledgerWriter: LedgerWriter,
        val orderRepository: OrderRepository,
        val campaignRepository: CampaignRepository,
        val lookupRepository: LookupRepository,
    )
}
