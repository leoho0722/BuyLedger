package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.capabilities.AICredentialResolver
import com.leoho.buyledger.shared.capabilities.AIModelMenuRepository
import com.leoho.buyledger.shared.capabilities.AIModelSelection
import com.leoho.buyledger.shared.capabilities.AppEnvironmentEventBus
import com.leoho.buyledger.shared.capabilities.AppEnvironmentEvents
import com.leoho.buyledger.shared.capabilities.BackendAIService
import com.leoho.buyledger.shared.capabilities.CalendarReminderScheduler
import com.leoho.buyledger.shared.capabilities.IssuedAICredentialSource
import com.leoho.buyledger.shared.capabilities.LedgerCalendarSource
import com.leoho.buyledger.shared.capabilities.PreferenceStorage
import com.leoho.buyledger.shared.capabilities.PreferencesRepository
import com.leoho.buyledger.shared.capabilities.SecureCredentialStorage
import com.leoho.buyledger.shared.coremodel.IdGenerator
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.CampaignEdits
import com.leoho.buyledger.shared.data.CampaignRepository
import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.DriverFactory
import com.leoho.buyledger.shared.data.LaunchLedger
import com.leoho.buyledger.shared.data.LedgerQueries
import com.leoho.buyledger.shared.data.LedgerQueryLoader
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.LedgerWriter
import com.leoho.buyledger.shared.data.LookupEdits
import com.leoho.buyledger.shared.data.LookupRepository
import com.leoho.buyledger.shared.data.OrderEdits
import com.leoho.buyledger.shared.data.OrderRepository
import com.leoho.buyledger.shared.data.photo.StagedPhotos
import com.leoho.buyledger.shared.presentation.StoreRuntime
import com.leoho.buyledger.shared.presentation.campaigns.CampaignAutoCloseSchedule
import com.leoho.buyledger.shared.presentation.campaigns.CampaignReminderQueue
import kotlinx.coroutines.CoroutineDispatcher
import org.koin.core.annotation.KoinExperimentalAPI
import org.koin.dsl.module
import org.koin.test.verify.definition
import org.koin.test.verify.injectedParameters
import org.koin.test.verify.verify
import kotlin.test.Test
import kotlin.time.Clock

/** 檢查共用模組的依賴沒有漏註冊 */
class SharedKoinVerifyTest {

    // spectra-scenario: kmp-shared-module / A binding is removed
    /** 驗證對外提供的每個型別都有註冊；`verify()` 只檢查建構子參數，所以用 `ExposedTypes` 列出這些型別 */
    @OptIn(KoinExperimentalAPI::class)
    @Test
    fun verify_共用模組_對外提供的型別都有註冊() {
        // Given
        val module = module {
            includes(sharedModules(makeConfiguration()) + capabilityModule(makeConfiguration()))
            single {
                ExposedTypes(
                    get(), get(), get(), get(), get(), get(), get(), get(), get(), get(), get(), get(), get(), get(),
                    get(), get(), get(), get(), get(), get(), get(),
                )
            }
        }

        // When / Then
        module.verify(
            // `DriverFactory`、`NameCollator`、`StoreRuntime` 與平台能力由各平台的模組註冊，執行緒與每種查詢的來源由定義直接傳入，
            // 都不在共用模組的註冊裡
            injections = injectedParameters(
                definition<DatabaseHandle>(DriverFactory::class, CoroutineDispatcher::class),
                definition<LookupRepository>(NameCollator::class),
                definition<LedgerQueries>(LedgerQuerySource::class),
                definition<PreferencesRepository>(PreferenceStorage::class),
                definition<AppEnvironmentEventBus>(AppEnvironmentEvents::class),
                definition<IssuedAICredentialSource>(BackendAIService::class),
                definition<AICredentialResolver>(SecureCredentialStorage::class),
                definition<AIModelMenuRepository>(BackendAIService::class, PreferenceStorage::class),
                definition<AIModelSelection>(Boolean::class),
                definition<CampaignReminderQueue>(
                    StoreRuntime::class,
                    CalendarReminderScheduler::class,
                    LedgerCalendarSource::class,
                ),
            ),
        )
    }

    /**
     * 容器對外提供的型別，新增取用函式時一併加入
     *
     * @property clock 時鐘
     * @property idGenerator 識別碼產生器
     * @property databaseHandle 共用資料庫的連線
     * @property launchLedger 啟動準備使用的帳本入口
     * @property ledgerWriter 帳本寫入的唯一入口
     * @property orderRepository 訂單的讀寫
     * @property campaignRepository 開團的讀寫
     * @property lookupRepository 主檔的讀寫
     * @property campaignEdits 畫面使用的開團寫入
     * @property lookupEdits 畫面使用的主檔寫入
     * @property orderEdits 畫面使用的訂單寫入
     * @property stagedPhotos 查詢與刪除暫存照片
     * @property ledgerQueries 帳本每一種查詢的來源
     * @property ledgerQueryLoader 帳本查詢讀取一次的方式
     * @property preferencesRepository 偏好設定目前的值
     * @property environmentEventBus App 執行環境的事件
     * @property credentialResolver 決定 AI 摘要要用哪一個憑證
     * @property modelMenus 後端提供的 AI 模型選單
     * @property modelSelection 決定 AI 摘要使用哪一個模型
     * @property autoCloseSchedule 自動停止收單最後一次評估的日期
     * @property reminderQueue 行事曆提醒
     */
    @Suppress("unused")
    private class ExposedTypes(
        val clock: Clock,
        val idGenerator: IdGenerator,
        val databaseHandle: DatabaseHandle,
        val launchLedger: LaunchLedger,
        val ledgerWriter: LedgerWriter,
        val orderRepository: OrderRepository,
        val campaignRepository: CampaignRepository,
        val lookupRepository: LookupRepository,
        val campaignEdits: CampaignEdits,
        val lookupEdits: LookupEdits,
        val orderEdits: OrderEdits,
        val stagedPhotos: StagedPhotos,
        val ledgerQueries: LedgerQueries,
        val ledgerQueryLoader: LedgerQueryLoader,
        val preferencesRepository: PreferencesRepository,
        val environmentEventBus: AppEnvironmentEventBus,
        val credentialResolver: AICredentialResolver,
        val modelMenus: AIModelMenuRepository,
        val modelSelection: AIModelSelection,
        val autoCloseSchedule: CampaignAutoCloseSchedule,
        val reminderQueue: CampaignReminderQueue,
    )
}
