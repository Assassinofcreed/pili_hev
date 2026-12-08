package com.example.piliplus

import java.nio.FloatBuffer

/** Small raw-model RGBA mask: black RGB, confidence/matte-derived alpha. */
internal object PersonMaskAlpha {
    data class EncodedMask(
        val hasForeground: Boolean,
        val rgba: ByteArray,
    )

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

    /**
     * Post-processes a continuous RVM alpha matte into a clean RGBA mask:
     * 1. Soft-threshold curve calibrated for RVM [0.12, 0.72]
     * 2. 3x3 isolated noise suppression & 1px pinhole fill
     * 3. Motion-adaptive soft 1px edge dilation when subjects move quickly
     * 4. Foreground coverage gate to skip empty-frame RGBA transfers
     */
    fun encodeMatte(
        alpha: FloatArray,
        width: Int,
        height: Int,
        motionLevel: Float = 0f,
        scratchA: FloatArray? = null,
        scratchB: FloatArray? = null,
        outRgba: ByteArray? = null,
    ): EncodedMask {
        require(width in 1..1024 && height in 1..1024)
        val count = width * height
        require(alpha.size >= count)

        val bufA = if (scratchA != null && scratchA.size >= count) scratchA else FloatArray(count)
        val bufB = if (scratchB != null && scratchB.size >= count) scratchB else FloatArray(count)

        // 1. Calibrated soft-threshold curve
        for (i in 0 until count) {
            val v = alpha[i]
            val t = if (v.isFinite()) ((v - 0.12f) / 0.60f).coerceIn(0f, 1f) else 0f
            bufA[i] = t * t * (3f - 2f * t)
        }

        // 2. 3x3 despeckle + 1px pinhole fill
        if (width >= 3 && height >= 3) {
            // Copy top and bottom rows
            System.arraycopy(bufA, 0, bufB, 0, width)
            System.arraycopy(bufA, (height - 1) * width, bufB, (height - 1) * width, width)
            for (y in 1 until height - 1) {
                val row = y * width
                bufB[row] = bufA[row]
                bufB[row + width - 1] = bufA[row + width - 1]
                for (x in 1 until width - 1) {
                    val idx = row + x
                    val cur = bufA[idx]
                    val up = bufA[idx - width]
                    val down = bufA[idx + width]
                    val left = bufA[idx - 1]
                    val right = bufA[idx + 1]

                    var strongCount = 0
                    if (up >= 0.25f) strongCount++
                    if (down >= 0.25f) strongCount++
                    if (left >= 0.25f) strongCount++
                    if (right >= 0.25f) strongCount++

                    if (cur > 0f && strongCount <= 1) {
                        bufB[idx] = 0f
                    } else if (cur < 0.5f && up >= 0.75f && down >= 0.75f && left >= 0.75f && right >= 0.75f) {
                        bufB[idx] = (up + down + left + right) * 0.25f
                    } else {
                        bufB[idx] = cur
                    }
                }
            }
        } else {
            System.arraycopy(bufA, 0, bufB, 0, count)
        }

        // 3. Motion-adaptive 1px soft edge dilation + 4. RGBA encode & coverage check
        val dilationWeight = ((motionLevel - 0.15f) / 0.65f).coerceIn(0f, 1f)
        val applyDilation = dilationWeight > 0.01f && width >= 3 && height >= 3
        val dilationScale = 0.85f * dilationWeight

        val bytes = if (outRgba != null && outRgba.size >= count * 4) outRgba else ByteArray(count * 4)
        var fgCount = 0

        if (applyDilation) {
            for (y in 0 until height) {
                val row = y * width
                val yMin = if (y > 0) y - 1 else 0
                val yMax = if (y < height - 1) y + 1 else height - 1
                for (x in 0 until width) {
                    val idx = row + x
                    val cur = bufB[idx]
                    val xMin = if (x > 0) x - 1 else 0
                    val xMax = if (x < width - 1) x + 1 else width - 1
                    var maxN = cur
                    for (ny in yMin..yMax) {
                        val nRow = ny * width
                        for (nx in xMin..xMax) {
                            val nv = bufB[nRow + nx]
                            if (nv > maxN) maxN = nv
                        }
                    }
                    val outVal = maxOf(cur, maxN * dilationScale)
                    val byteAlpha = (outVal * 255f + 0.5f).toInt().coerceIn(0, 255)
                    if (byteAlpha >= 16) fgCount++
                    val o = idx * 4
                    bytes[o] = 0
                    bytes[o + 1] = 0
                    bytes[o + 2] = 0
                    bytes[o + 3] = byteAlpha.toByte()
                }
            }
        } else {
            for (i in 0 until count) {
                val byteAlpha = (bufB[i] * 255f + 0.5f).toInt().coerceIn(0, 255)
                if (byteAlpha >= 16) fgCount++
                val o = i * 4
                bytes[o] = 0
                bytes[o + 1] = 0
                bytes[o + 2] = 0
                bytes[o + 3] = byteAlpha.toByte()
            }
        }

        val minFg = if (count >= 1000) maxOf(8, count / 1000) else 1
        if (fgCount < minFg) {
            return EncodedMask(hasForeground = false, rgba = ByteArray(0))
        }
        return EncodedMask(hasForeground = true, rgba = bytes)
    }
}
