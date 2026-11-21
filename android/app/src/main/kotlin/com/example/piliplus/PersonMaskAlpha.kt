package com.example.piliplus

import java.nio.FloatBuffer

/** Small raw-model RGBA mask: black RGB, confidence-derived alpha. */
internal object PersonMaskAlpha {
    fun encode(confidence: FloatBuffer, width: Int, height: Int): ByteArray {
        require(width in 1..1024 && height in 1..1024)
        val count = width * height
        require(confidence.remaining() >= count)
        val bytes = ByteArray(count * 4)
        for (i in 0 until count) {
            val value = confidence.get()
            val t = if (value.isFinite()) ((value - .4f) / .3f).coerceIn(0f, 1f) else 0f
            val smooth = t * t * (3f - 2f * t)
            bytes[i * 4 + 3] = (smooth * 255f + .5f).toInt().toByte()
        }
        return bytes
    }
}
