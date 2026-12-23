package com.leoho.buyledger.shared.interopprobe

import kotlin.experimental.ExperimentalNativeApi
import kotlin.native.ref.WeakReference
import kotlin.native.runtime.GC
import kotlin.native.runtime.NativeRuntimeApi
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

/** 物件在兩種語言都沒有人使用之後是否釋放 */
@OptIn(ExperimentalNativeApi::class, NativeRuntimeApi::class)
public class LifetimeProbe {

    private val createdObjects = mutableListOf<WeakReference<ProbeObject>>()
    private val mutableCurrent = MutableStateFlow<ProbeObject?>(null)

    /** 目前由 Kotlin 持有的物件 */
    public val current: StateFlow<ProbeObject?> = mutableCurrent.asStateFlow()

    /** 建立新的物件，取代 [current] */
    public fun replaceCurrent(): ProbeObject {
        val created = ProbeObject(createdObjects.size)
        createdObjects += WeakReference(created)
        mutableCurrent.value = created
        return created
    }

    /** 不再持有 [current] */
    public fun clearCurrent() {
        mutableCurrent.value = null
    }

    /** 回收之後還存在的物件數量 */
    public fun liveObjectCount(): Int {
        collectGarbage()
        return createdObjects.count { it.get() != null }
    }

    /** 回收 Kotlin 不再使用的物件；前一次放開的 Swift 物件要到下一次才會回收 */
    public fun collectGarbage() {
        repeat(COLLECTION_COUNT) { GC.collect() }
    }

    private companion object {
        const val COLLECTION_COUNT = 3
    }
}

/** 交給 Swift 使用的物件 */
public class ProbeObject internal constructor(public val index: Int)
