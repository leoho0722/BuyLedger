package com.leoho.buyledger.buildlogic

/** 共用模組會編譯的平台 */
internal enum class ModulePlatform { IOS, ANDROID }

/**
 * 共用模組的分層表：模組只能依賴較低層的模組
 *
 * `buyledger.shared-module` 外掛也讀這張表，決定每個模組要編譯哪些平台
 */
internal object ModuleLayers {

    /** 組裝根；iOS App 只直接使用這個模組 */
    private const val BRIDGE = ":bridge"

    private val everyPlatform = ModulePlatform.entries.toSet()

    /** 各模組所在的層與平台；第 0 層是最底層 */
    private val modules = mapOf(
        ":core-model" to Module(layer = 0, everyPlatform),
        ":domain" to Module(layer = 1, everyPlatform),
        ":capabilities" to Module(layer = 1, everyPlatform),
        ":interop-probe" to Module(layer = 1, setOf(ModulePlatform.IOS), isDebugOnly = true),
        ":data" to Module(layer = 2, everyPlatform),
        ":migration" to Module(layer = 3, setOf(ModulePlatform.IOS)),
        ":presentation" to Module(layer = 3, everyPlatform),
        ":network" to Module(layer = 3, setOf(ModulePlatform.ANDROID)),
        BRIDGE to Module(layer = 4, everyPlatform),
    )

    /** [module] 要編譯的平台；不在分層表的模組會讓建置失敗 */
    fun platforms(module: String): Set<ModulePlatform> =
        requireNotNull(modules[module]) { "$module 不在模組分層表" }.platforms

    /**
     * 找出分層表不允許的依賴
     *
     * @param dependencies 各模組路徑與它宣告依賴的模組路徑
     * @return 每個違規一則說明；沒有違規時是空清單
     */
    fun violations(dependencies: Map<String, Set<String>>): List<String> =
        dependencies.toSortedMap().flatMap { (module, targets) ->
            if (module !in modules) {
                listOf("$module 不在模組分層表")
            } else {
                targets.sorted()
                    .filterNot { target -> isAllowed(module, target) }
                    .map { target -> "$module 不可依賴 $target" }
            }
        }

    /** [module] 是否可以依賴 [target] */
    private fun isAllowed(module: String, target: String): Boolean {
        val targetModule = modules[target] ?: return false
        if (targetModule.isDebugOnly && module != BRIDGE) return false
        return targetModule.layer < modules.getValue(module).layer
    }

    /**
     * 分層表的一列
     *
     * @property layer 所在的層
     * @property platforms 要編譯的平台
     * @property isDebugOnly 是否只在 Debug 建置使用；這種模組只有 `:bridge` 可以依賴
     */
    private class Module(val layer: Int, val platforms: Set<ModulePlatform>, val isDebugOnly: Boolean = false)
}
