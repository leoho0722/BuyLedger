package com.leoho.buyledger.buildlogic

/** 共用模組的分層表：模組只能依賴較低層的模組 */
internal object ModuleLayers {

    /** 各模組所在的層；0 是最底層 */
    private val layers = mapOf(
        ":core-model" to 0,
        ":domain" to 1,
        ":capabilities" to 1,
        INTEROP_PROBE to 1,
        ":data" to 2,
        ":migration" to 3,
        ":presentation" to 3,
        ":network" to 3,
        BRIDGE to 4,
    )

    /** 互通驗證用的模組，只有 `:bridge` 可以依賴 */
    private const val INTEROP_PROBE = ":interop-probe"

    /** 組裝根；iOS App 只直接使用這個模組 */
    private const val BRIDGE = ":bridge"

    /**
     * 找出分層表不允許的依賴
     *
     * @param dependencies 各模組路徑與它宣告依賴的模組路徑
     * @return 每個違規一則說明；沒有違規時是空清單
     */
    fun violations(dependencies: Map<String, Set<String>>): List<String> =
        dependencies.toSortedMap().flatMap { (module, targets) ->
            if (module !in layers) {
                listOf("$module 不在模組分層表")
            } else {
                targets.sorted()
                    .filterNot { target -> isAllowed(module, target) }
                    .map { target -> "$module 不可依賴 $target" }
            }
        }

    /** [module] 是否可以依賴 [target] */
    private fun isAllowed(module: String, target: String): Boolean {
        val targetLayer = layers[target] ?: return false
        if (target == INTEROP_PROBE && module != BRIDGE) return false
        return targetLayer < layers.getValue(module)
    }
}
