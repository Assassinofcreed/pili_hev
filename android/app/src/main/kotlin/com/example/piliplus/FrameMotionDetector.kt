package com.example.piliplus

import kotlin.math.abs

/**
 * Lightweight 16x9 luma grid analyzer for scene-cut detection and motion intensity.
 * Pure Kotlin so it runs in JVM unit tests without Android dependencies.
 */
internal class FrameMotionDetector {
    data class MotionMetrics(
        val sceneCut: Boolean,
        val motionLevel: Float,
        val mad: Float,
    )

    companion object {
        private const val GRID_W = 16
        private const val GRID_H = 9
        private const val GRID_SIZE = GRID_W * GRID_H
        private const val SCENE_CUT_MAD = 0.22f
        private const val MOTION_FLOOR = 0.015f
        private const val MOTION_SPAN = 0.12f
    }

    private val prevGrid = FloatArray(GRID_SIZE)
    private val currGrid = FloatArray(GRID_SIZE)
    private var hasPrev = false
    private var lastWidth = 0
    private var lastHeight = 0

    fun analyze(pixels: IntArray, width: Int, height: Int): MotionMetrics {
        require(width > 0 && height > 0 && pixels.size >= width * height)

        for (gy in 0 until GRID_H) {
            val y = ((gy + 0.5f) * height / GRID_H).toInt().coerceIn(0, height - 1)
            val rowOffset = y * width
            for (gx in 0 until GRID_W) {
                val x = ((gx + 0.5f) * width / GRID_W).toInt().coerceIn(0, width - 1)
                val px = pixels[rowOffset + x]
                val r = (px ushr 16) and 0xFF
                val g = (px ushr 8) and 0xFF
                val b = px and 0xFF
                val luma = (77 * r + 150 * g + 29 * b) ushr 8
                currGrid[gy * GRID_W + gx] = luma.toFloat()
            }
        }

        if (!hasPrev || width != lastWidth || height != lastHeight) {
            System.arraycopy(currGrid, 0, prevGrid, 0, GRID_SIZE)
            hasPrev = true
            lastWidth = width
            lastHeight = height
            return MotionMetrics(sceneCut = true, motionLevel = 0f, mad = 1f)
        }

        var sumAbsDiff = 0f
        for (i in 0 until GRID_SIZE) {
            sumAbsDiff += abs(currGrid[i] - prevGrid[i])
        }
        val mad = sumAbsDiff / (GRID_SIZE * 255f)
        val sceneCut = mad >= SCENE_CUT_MAD
        val motionLevel = if (sceneCut) {
            0f
        } else {
            ((mad - MOTION_FLOOR) / MOTION_SPAN).coerceIn(0f, 1f)
        }

        System.arraycopy(currGrid, 0, prevGrid, 0, GRID_SIZE)
        return MotionMetrics(sceneCut = sceneCut, motionLevel = motionLevel, mad = mad)
    }

    fun reset() {
        hasPrev = false
        lastWidth = 0
        lastHeight = 0
    }
}
