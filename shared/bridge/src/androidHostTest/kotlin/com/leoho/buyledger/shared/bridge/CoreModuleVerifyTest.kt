package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.coremodel.IdGenerator
import kotlin.test.Test
import kotlin.time.Clock
import org.koin.core.annotation.KoinExperimentalAPI
import org.koin.dsl.module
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
            includes(sharedModules())
            single { ExposedTypes(get(), get()) }
        }

        // When / Then
        module.verify()
    }

    /** 容器對外提供的型別，新增取用函式時一併加入 */
    @Suppress("unused")
    private class ExposedTypes(val clock: Clock, val idGenerator: IdGenerator)
}
