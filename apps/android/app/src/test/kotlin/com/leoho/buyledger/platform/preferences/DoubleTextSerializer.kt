package com.leoho.buyledger.platform.preferences

import kotlinx.serialization.KSerializer
import kotlinx.serialization.descriptors.PrimitiveKind
import kotlinx.serialization.descriptors.PrimitiveSerialDescriptor
import kotlinx.serialization.descriptors.SerialDescriptor
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder

/** 案例表以字串表示的浮點數，才寫得出 `NaN` 與全部的位數 */
internal object DoubleTextSerializer : KSerializer<Double> {

    /** 在檔案裡是字串 */
    override val descriptor: SerialDescriptor = PrimitiveSerialDescriptor("DoubleText", PrimitiveKind.STRING)

    /**
     * 讀取浮點數
     *
     * @param decoder 檔案的內容
     * @return 浮點數
     * @throws NumberFormatException 不是數字時
     */
    override fun deserialize(decoder: Decoder): Double = decoder.decodeString().toDouble()

    /**
     * 寫出浮點數
     *
     * @param encoder 要寫入的檔案
     * @param value 浮點數
     */
    override fun serialize(encoder: Encoder, value: Double) = encoder.encodeString(value.toString())
}
