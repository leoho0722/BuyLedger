package com.leoho.buyledger.buildlogic

/** 共用模組會編譯的平台 */
internal enum class ModulePlatform {
    /** iOS 實機與 arm64 模擬器 */
    IOS,

    /** Android 函式庫 */
    ANDROID,
}

/**
 * 共用模組的分層表：模組只能依賴較低層的模組
 *
 * `buyledger.shared-module` 外掛也讀這張表，決定每個模組要編譯哪些平台
 */
internal object ModuleLayers {

    /** 組裝根；iOS App 只直接使用這個模組 */
    private const val BRIDGE = ":bridge"

    /** 全部平台，給每個平台都要編譯的模組使用 */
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
        ":debug-support" to Module(layer = 3, everyPlatform, isDebugOnly = true),
        ":network" to Module(layer = 3, setOf(ModulePlatform.ANDROID)),
        BRIDGE to Module(layer = 4, everyPlatform),
    )

    /**
     * 查詢分層表裡一個模組要編譯的平台
     *
     * @param module 模組路徑，例如 `:core-model`
     * @return 要編譯的平台
     * @throws IllegalArgumentException 模組不在分層表時，會讓建置失敗
     */
    fun platforms(module: String): Set<ModulePlatform> = requireNotNull(modules[module]) { "$module 不在模組分層表" }.platforms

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
                targets
                    .sorted()
                    .filterNot { target -> isAllowed(module, target) }
                    .map { target -> "$module 不可依賴 $target" }
            }
        }

    /**
     * 模組能不能用到另一個模組的宣告
     *
     * @param module 依賴方的模組路徑，要在分層表裡
     * @param target 另一個模組路徑
     * @return 是自己，或分層表允許依賴時是 `true`
     */
    fun canUse(module: String, target: String): Boolean = module == target || isAllowed(module, target)

    /**
     * 依分層表判斷一個依賴是否允許
     *
     * 目標要在分層表而且位於較低層；只在 Debug 建置使用的模組另外限定只有 `:bridge` 可以依賴
     *
     * @param module 依賴方的模組路徑，要在分層表裡
     * @param target 被依賴的模組路徑
     * @return 允許時是 `true`
     */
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
    private class Module(
        val layer: Int,
        val platforms: Set<ModulePlatform>,
        val isDebugOnly: Boolean = false,
    )
}
