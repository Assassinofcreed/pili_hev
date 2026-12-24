package com.example.piliplus

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import ai.onnxruntime.TensorInfo
import android.content.Context
import java.io.File
import java.nio.FloatBuffer
import kotlin.math.roundToInt

/**
 * Thread-confined RobustVideoMatting (MobileNetV3 FP32) engine running on ONNX Runtime + XNNPACK.
 * Maintains recurrent hidden states (r1..r4) across consecutive video frames and resets them on
 * scene cuts, seeks, or resolution changes.
 */
internal class RvmPersonSegmenter(private val context: Context) {
    companion object {
        private const val ASSET_PATH = "models/rvm_mobilenetv3_fp32.onnx"
        private const val CACHE_DIR = "pili_mask"
        private const val CACHE_FILE = "rvm_mobilenetv3_fp32.onnx"
        private const val EXPECTED_BYTES = 14_975_696L
        private val OUTPUT_NAMES = setOf("pha", "r1o", "r2o", "r3o", "r4o")
        private val ZERO_REC_DATA = floatArrayOf(0f)
        private val ZERO_REC_SHAPE = longArrayOf(1L, 1L, 1L, 1L)
        private val DOWNSAMPLE_SHAPE = longArrayOf(1L)
    }

    private val env: OrtEnvironment = OrtEnvironment.getEnvironment()
    private val session: OrtSession

    private var srcFloats = FloatArray(0)
    private var phaFloats = FloatArray(0)
    private var recData: Array<FloatArray>? = null
    private var recShapes: Array<LongArray>? = null
    private var lastWidth = 0
    private var lastHeight = 0
    private var lastDownsample = 0f

    init {
        val modelFile = ensureModelExtracted()
        val threads = Runtime.getRuntime().availableProcessors().coerceIn(2, 4)
        session = OrtSession.SessionOptions().use { opts ->
            opts.setOptimizationLevel(OrtSession.SessionOptions.OptLevel.ALL_OPT)
            opts.setIntraOpNumThreads(threads)
            opts.setInterOpNumThreads(1)
            opts.setExecutionMode(OrtSession.SessionOptions.ExecutionMode.SEQUENTIAL)
            // Do not register XNNPACK EP: ORT 1.32.0's XNNPACK Resize partitioner aborts
            // with SIGABRT on RVM's Resize (pytorch_half_pixel / exclude_outside) nodes.
            // Built-in CPU EP (MLAS ARM64 NEON) runs cleanly without graph-partition aborts.
            env.createSession(modelFile.absolutePath, opts)
        }
    }

    private fun ensureModelExtracted(): File {
        val dir = File(context.noBackupFilesDir, CACHE_DIR)
        if (!dir.exists()) dir.mkdirs()
        val target = File(dir, CACHE_FILE)
        if (target.isFile && target.length() == EXPECTED_BYTES) {
            return target
        }
        val tmp = File(dir, "$CACHE_FILE.tmp")
        try {
            context.assets.open(ASSET_PATH).use { input ->
                tmp.outputStream().use { output ->
                    input.copyTo(output, bufferSize = 64 * 1024)
                }
            }
            if (target.exists()) target.delete()
            if (!tmp.renameTo(target)) {
                tmp.copyTo(target, overwrite = true)
                tmp.delete()
            }
        } catch (e: Exception) {
            tmp.delete()
            throw e
        }
        check(target.isFile && target.length() > 0L) { "Failed to extract RVM model asset" }
        return target
    }

    fun segment(pixels: IntArray, width: Int, height: Int, resetState: Boolean): FloatArray {
        val plane = width * height
        require(width > 0 && height > 0 && pixels.size >= plane)

        val rawDs = (160f / maxOf(width, height)).coerceIn(0.40f, 0.75f)
        val downsampleRatio = (rawDs * 20f).roundToInt() / 20f

        if (resetState ||
            recData == null ||
            width != lastWidth ||
            height != lastHeight ||
            downsampleRatio != lastDownsample
        ) {
            resetRecurrentState()
        }

        if (srcFloats.size != plane * 3) {
            srcFloats = FloatArray(plane * 3)
        }
        if (phaFloats.size != plane) {
            phaFloats = FloatArray(plane)
        }

        val inv255 = 1f / 255f
        val plane2 = plane * 2
        for (i in 0 until plane) {
            val px = pixels[i]
            srcFloats[i] = ((px ushr 16) and 0xFF) * inv255
            srcFloats[plane + i] = ((px ushr 8) and 0xFF) * inv255
            srcFloats[plane2 + i] = (px and 0xFF) * inv255
        }

        val currentRecData = recData
        val currentRecShapes = recShapes

        var srcTensor: OnnxTensor? = null
        var r1Tensor: OnnxTensor? = null
        var r2Tensor: OnnxTensor? = null
        var r3Tensor: OnnxTensor? = null
        var r4Tensor: OnnxTensor? = null
        var dsTensor: OnnxTensor? = null
        var result: OrtSession.Result? = null

        try {
            srcTensor = OnnxTensor.createTensor(
                env,
                FloatBuffer.wrap(srcFloats),
                longArrayOf(1L, 3L, height.toLong(), width.toLong()),
            )
            r1Tensor = OnnxTensor.createTensor(
                env,
                FloatBuffer.wrap(currentRecData?.get(0) ?: ZERO_REC_DATA),
                currentRecShapes?.get(0) ?: ZERO_REC_SHAPE,
            )
            r2Tensor = OnnxTensor.createTensor(
                env,
                FloatBuffer.wrap(currentRecData?.get(1) ?: ZERO_REC_DATA),
                currentRecShapes?.get(1) ?: ZERO_REC_SHAPE,
            )
            r3Tensor = OnnxTensor.createTensor(
                env,
                FloatBuffer.wrap(currentRecData?.get(2) ?: ZERO_REC_DATA),
                currentRecShapes?.get(2) ?: ZERO_REC_SHAPE,
            )
            r4Tensor = OnnxTensor.createTensor(
                env,
                FloatBuffer.wrap(currentRecData?.get(3) ?: ZERO_REC_DATA),
                currentRecShapes?.get(3) ?: ZERO_REC_SHAPE,
            )
            dsTensor = OnnxTensor.createTensor(
                env,
                FloatBuffer.wrap(floatArrayOf(downsampleRatio)),
                DOWNSAMPLE_SHAPE,
            )

            val inputs = mapOf(
                "src" to srcTensor,
                "r1i" to r1Tensor,
                "r2i" to r2Tensor,
                "r3i" to r3Tensor,
                "r4i" to r4Tensor,
                "downsample_ratio" to dsTensor,
            )
            result = session.run(inputs, OUTPUT_NAMES)

            val phaTensor = result.get("pha").get() as OnnxTensor
            phaTensor.floatBuffer.get(phaFloats, 0, plane)

            val nextData = recData ?: Array(4) { FloatArray(0) }
            val nextShapes = recShapes ?: Array(4) { LongArray(0) }
            val recNames = arrayOf("r1o", "r2o", "r3o", "r4o")
            for (i in 0 until 4) {
                val rTensor = result.get(recNames[i]).get() as OnnxTensor
                val fb = rTensor.floatBuffer
                val count = fb.remaining()
                if (nextData[i].size != count) {
                    nextData[i] = FloatArray(count)
                }
                fb.get(nextData[i], 0, count)
                nextShapes[i] = (rTensor.info as TensorInfo).shape.clone()
            }
            recData = nextData
            recShapes = nextShapes
            lastWidth = width
            lastHeight = height
            lastDownsample = downsampleRatio
            return phaFloats
        } finally {
            result?.close()
            dsTensor?.close()
            r4Tensor?.close()
            r3Tensor?.close()
            r2Tensor?.close()
            r1Tensor?.close()
            srcTensor?.close()
        }
    }

    fun resetRecurrentState() {
        recData = null
        recShapes = null
        lastWidth = 0
        lastHeight = 0
        lastDownsample = 0f
    }

    fun close() {
        resetRecurrentState()
        runCatching { session.close() }
    }
}
