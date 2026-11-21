package com.example.piliplus

import android.content.Context
import android.graphics.Bitmap
import android.os.SystemClock
import android.os.Handler
import android.os.Looper
import android.util.Log
import com.google.mlkit.common.internal.CommonComponentRegistrar
import com.google.mlkit.common.sdkinternal.MlKitContext
import com.google.mlkit.vision.common.internal.VisionCommonRegistrar
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.face.FaceDetection
import com.google.mlkit.vision.face.FaceDetector
import com.google.mlkit.vision.face.FaceDetectorOptions
import com.google.mlkit.vision.face.internal.FaceRegistrar
import com.google.mlkit.vision.segmentation.Segmentation
import com.google.mlkit.vision.segmentation.Segmenter
import com.google.mlkit.vision.segmentation.selfie.SelfieSegmenterOptions
import com.google.mlkit.vision.segmentation.internal.SegmentationRegistrar
import com.alexmercerind.media_kit_video.VideoOutput
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.io.File
import java.util.concurrent.Executors
import org.json.JSONArray
import org.json.JSONObject

/** Consumes only downscaled video pixels, never camera input or files. */
class LocalFaceMaskPlugin(
    private val frameCapture: ((Long, VideoOutput.FrameCallback) -> Unit)? = null
) : FlutterPlugin, MethodChannel.MethodCallHandler {
    private var channel: MethodChannel? = null
    private var detector: FaceDetector? = null
    private var segmenter: Segmenter? = null
    private var mode = "person"
    @Volatile private var resetPending = false
    @Volatile private var detached = false
    private var lastSurfaceGeneration = -1L
    private val main = Handler(Looper.getMainLooper())
    private var applicationContext: Context? = null
    @Volatile private var busy = false
    @Volatile private var generation = 0
    private var reportedReady = false
    private var reportedFace = false
    private var executor = Executors.newSingleThreadExecutor()
    private var diagnosticExecutor = Executors.newSingleThreadExecutor()
    private var diagnosticFile: File? = null
    private val diagnosticState = JSONObject()
    private val diagnosticEvents = ArrayDeque<JSONObject>()

    private fun errorDetails(error: Throwable): String =
        (error.javaClass.simpleName + ": " + error.message.orEmpty() + " @ " +
            error.stackTrace.take(4).joinToString(" <- "))
            .replace(Regex("https?://\\S+"), "[url]").take(400)

    // Bounded stage metadata only. No pixels, video URLs, or account data.
    @Synchronized
    private fun record(stage: String, fields: Map<String, Any?> = emptyMap()) {
        val event = JSONObject().put("stage", stage).put("timeMs", System.currentTimeMillis())
        for ((key, value) in fields) {
            if (key in setOf("cid", "width", "height", "faces", "elapsedMs", "captureMs", "error",
                    "mode", "fps", "inferenceMs", "encodeMs", "displayMs", "maskWidth", "maskHeight",
                    "uiP95Ms", "rasterP95Ms", "slowRatio", "frameCount", "surfaceGeneration")) {
                event.put(key, if (value is String) value.take(400) else value)
            }
        }
        diagnosticState.put("latest", event)
        if (event.has("error")) diagnosticState.put("lastFailure", event)
        if (stage == "mask-ready") diagnosticState.put("lastResult", event)
        diagnosticEvents.addLast(event)
        while (diagnosticEvents.size > 12) diagnosticEvents.removeFirst()
        diagnosticState.put("events", JSONArray(diagnosticEvents.toList()))
        val snapshot = diagnosticState.toString()
        val file = diagnosticFile ?: return
        if (diagnosticExecutor.isShutdown) return
        diagnosticExecutor.execute {
            try {
                val temporary = File(file.path + ".tmp")
                temporary.writeText(snapshot)
                if (!temporary.renameTo(file)) temporary.delete()
            } catch (_: Exception) {
                // Diagnostics must never interrupt playback or inference.
            }
        }
    }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        detached = false
        applicationContext = binding.applicationContext
        if (executor.isShutdown) executor = Executors.newSingleThreadExecutor()
        if (diagnosticExecutor.isShutdown) diagnosticExecutor = Executors.newSingleThreadExecutor()
        diagnosticFile = File(binding.applicationContext.filesDir, "local-face-mask-status.json")
        diagnosticState.put("pid", android.os.Process.myPid()).put("schema", 1)
        channel = MethodChannel(binding.binaryMessenger, "piliplus/local_face_mask").also {
            it.setMethodCallHandler(this)
        }
        record("plugin-attached")
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> {
                record(call.argument<String>("stage") ?: "unknown",
                    call.argument<Map<String, Any?>>("fields") ?: emptyMap())
                result.success(null)
            }
            "release", "reset" -> {
                record(if (call.method == "release") "released" else "stream-reset")
                generation++
                resetPending = true
                if (!busy) closeModels()
                result.success(null)
            }
            "infer" -> infer(call, result)
            "detect" -> try {
                detect(call, result)
            } catch (error: Exception) {
                record("native-unavailable", mapOf("error" to errorDetails(error)))
                result.error("detect_unavailable", errorDetails(error), null)
            }
            "prepare" -> try {
                getDetector()
                record("model-ready")
                result.success(null)
            } catch (error: Exception) {
                record("native-unavailable", mapOf("error" to errorDetails(error)))
                result.error("detect_unavailable", errorDetails(error), null)
            }
            else -> result.notImplemented()
        }
    }

    private fun getDetector(): FaceDetector {
        detector?.let { return it }
        record("model-create")
        // Coupled to the pinned bundled ML Kit dependency. Avoid manifest-based
        // lazy discovery: the target device returned no face factory from it.
        // The automatic provider is removed so this is the first initialization.
        initializeModels()
        return FaceDetection.getClient(
            FaceDetectorOptions.Builder()
                .setPerformanceMode(FaceDetectorOptions.PERFORMANCE_MODE_FAST)
                .setMinFaceSize(0.08f)
                .build()
        ).also { detector = it }
    }

    private fun initializeModels() {
        MlKitContext.initializeIfNeeded(checkNotNull(applicationContext), listOf(
            CommonComponentRegistrar(), VisionCommonRegistrar(), FaceRegistrar(), SegmentationRegistrar()
        ))
    }

    private fun getSegmenter(): Segmenter {
        segmenter?.let { return it }
        initializeModels()
        return Segmentation.getClient(SelfieSegmenterOptions.Builder()
            .setDetectorMode(SelfieSegmenterOptions.STREAM_MODE)
            .enableRawSizeMask().build()).also { segmenter = it }
    }

    /** Called only when idle or after the asynchronous task has completed. */
    private fun closeModels() {
        detector?.close()
        segmenter?.close()
        detector = null
        segmenter = null
        resetPending = false
        lastSurfaceGeneration = -1L
        reportedReady = false
        reportedFace = false
    }

    private fun infer(call: MethodCall, result: MethodChannel.Result) {
        val handle = call.argument<String>("handle")?.toLongOrNull()
        val requestId = call.argument<Number>("requestId")?.toLong()
        val requestedMode = call.argument<String>("mode")
        if (handle == null || requestId == null || requestedMode !in listOf("person", "face")) {
            result.error("invalid_request", "Expected video handle, requestId and mode", null)
            return
        }
        if (busy) {
            result.error("busy", "A local mask task is already running", null)
            return
        }
        try {
            if (resetPending || mode != requestedMode) closeModels()
            mode = requestedMode!!
            if (mode == "person") getSegmenter() else getDetector()
        } catch (error: Exception) {
            record("native-unavailable", mapOf("error" to errorDetails(error), "mode" to mode))
            result.error("model_unavailable", errorDetails(error), null)
            return
        }
        val capture = frameCapture
        if (capture == null) {
            result.error("capture_unavailable", "Native frame capture is not attached", null)
            return
        }
        busy = true
        val requestGeneration = generation
        val started = SystemClock.elapsedRealtime()
        try {
            capture(handle, object : VideoOutput.FrameCallback {
                override fun success(bitmap: Bitmap, width: Int, height: Int, surfaceGeneration: Long) {
                    val captureMs = SystemClock.elapsedRealtime() - started
                    // Ownership remains here until ML Kit's completion callback, even after reset/timeout.
                    executor.execute {
                        if (requestGeneration != generation) {
                            finishNative(bitmap, requestGeneration, result, mapOf("requestId" to requestId, "stale" to true))
                            return@execute
                        }
                        try {
                            if (lastSurfaceGeneration != -1L && lastSurfaceGeneration != surfaceGeneration) {
                                closeModels()
                            }
                            lastSurfaceGeneration = surfaceGeneration
                            val inferenceStarted = SystemClock.elapsedRealtime()
                            val input = InputImage.fromBitmap(bitmap, 0)
                            if (mode == "person") {
                                getSegmenter().process(input).addOnCompleteListener(executor) { task ->
                                    try {
                                        if (!task.isSuccessful) throw (task.exception ?: IllegalStateException("Segmentation failed"))
                                        val mask = task.result
                                        val inferenceMs = SystemClock.elapsedRealtime() - inferenceStarted
                                        val encodeStarted = SystemClock.elapsedRealtime()
                                        val rgba = PersonMaskAlpha.encode(mask.buffer.order(ByteOrder.nativeOrder()).asFloatBuffer(), mask.width, mask.height)
                                        finishNative(bitmap, requestGeneration, result, mapOf(
                                            "requestId" to requestId, "mode" to "person", "width" to width, "height" to height,
                                            "maskWidth" to mask.width, "maskHeight" to mask.height, "rgba" to rgba,
                                            "surfaceGeneration" to surfaceGeneration, "captureMs" to captureMs,
                                            "inferenceMs" to inferenceMs, "encodeMs" to SystemClock.elapsedRealtime() - encodeStarted))
                                    } catch (error: Exception) { failNative(bitmap, requestGeneration, result, error) }
                                }
                            } else {
                                getDetector().process(input).addOnCompleteListener(executor) { task ->
                                    try {
                                        if (!task.isSuccessful) throw (task.exception ?: IllegalStateException("Face detection failed"))
                                        val boxes = task.result.take(16).map { face ->
                                            val rect = face.boundingBox
                                            listOf(rect.left.toDouble() / width, rect.top.toDouble() / height,
                                                rect.right.toDouble() / width, rect.bottom.toDouble() / height)
                                        }
                                        finishNative(bitmap, requestGeneration, result, mapOf(
                                            "requestId" to requestId, "mode" to "face", "width" to width, "height" to height,
                                            "boxes" to boxes, "surfaceGeneration" to surfaceGeneration,
                                            "captureMs" to captureMs, "inferenceMs" to SystemClock.elapsedRealtime() - inferenceStarted))
                                    } catch (error: Exception) { failNative(bitmap, requestGeneration, result, error) }
                                }
                            }
                        } catch (error: Exception) { failNative(bitmap, requestGeneration, result, error) }
                    }
                }

                override fun error(message: String) {
                    main.post {
                        busy = false
                        if (resetPending) closeModels()
                        if (detached) executor.shutdown()
                        result.error("capture_unavailable", message, null)
                    }
                }
            })
        } catch (error: Exception) {
            busy = false
            result.error("capture_unavailable", errorDetails(error), null)
        }
    }

    private fun finishNative(bitmap: Bitmap, requestGeneration: Int, result: MethodChannel.Result, data: Map<String, Any>) {
        bitmap.recycle()
        main.post {
            busy = false
            if (resetPending || requestGeneration != generation) closeModels()
            if (detached) executor.shutdown()
            if (requestGeneration == generation) result.success(data)
            else result.success(mapOf("stale" to true))
        }
    }

    private fun failNative(bitmap: Bitmap, requestGeneration: Int, result: MethodChannel.Result, error: Exception) {
        bitmap.recycle()
        main.post {
            busy = false
            if (resetPending || requestGeneration != generation) closeModels()
            if (detached) executor.shutdown()
            if (requestGeneration == generation) record("native-failed", mapOf("mode" to mode, "error" to errorDetails(error)))
            result.error("infer_failed", errorDetails(error), null)
        }
    }

    private fun detect(call: MethodCall, result: MethodChannel.Result) {
        val width = call.argument<Int>("width") ?: 0
        val height = call.argument<Int>("height") ?: 0
        val pixels = call.argument<ByteArray>("rgba")
        if (width !in 1..640 || height !in 1..640 || pixels == null ||
            pixels.size != width * height * 4) {
            record("native-invalid-frame", mapOf("width" to width, "height" to height,
                "error" to "invalid_frame"))
            result.error("invalid_frame", "Expected RGBA video frame up to 640x640", null)
            return
        }
        if (busy) {
            result.error("busy", "A video frame is already being processed", null)
            return
        }
        val current = getDetector()
        busy = true
        val started = SystemClock.elapsedRealtime()
        val requestGeneration = generation
        if (!reportedReady) record("native-detect", mapOf("width" to width, "height" to height))
        // Bitmap conversion and inference are kept off the Android UI thread.
        executor.execute {
            var bitmap: Bitmap? = null
            try {
                val imageBitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                bitmap = imageBitmap
                imageBitmap.copyPixelsFromBuffer(ByteBuffer.wrap(pixels))
                current.process(InputImage.fromBitmap(imageBitmap, 0))
                    .addOnSuccessListener { faces ->
                        if (requestGeneration != generation) {
                            result.success(emptyList<List<Double>>())
                        } else {
                            if (!reportedReady || (!reportedFace && faces.isNotEmpty())) {
                                record("native-ready", mapOf("width" to width, "height" to height,
                                    "faces" to faces.size, "elapsedMs" to SystemClock.elapsedRealtime() - started))
                                Log.i("LocalFaceMask", "frame=${width}x${height} faces=${faces.size} elapsedMs=${SystemClock.elapsedRealtime() - started}")
                                reportedReady = true
                                if (faces.isNotEmpty()) reportedFace = true
                            }
                            result.success(faces.take(16).map { face ->
                                val rect = face.boundingBox
                                listOf(rect.left.toDouble() / width, rect.top.toDouble() / height,
                                    rect.right.toDouble() / width, rect.bottom.toDouble() / height)
                            })
                        }
                    }
                    .addOnFailureListener {
                        if (requestGeneration == generation) {
                            record("native-failed", mapOf("error" to errorDetails(it)))
                        }
                        result.error("detect_failed", it.javaClass.simpleName, null)
                    }
                    .addOnCompleteListener {
                        imageBitmap.recycle()
                        busy = false
                        if (resetPending) closeModels()
                        if (detached) executor.shutdown()
                    }
            } catch (error: Exception) {
                bitmap?.recycle()
                // Result callbacks must be delivered on the platform thread.
                android.os.Handler(android.os.Looper.getMainLooper()).post {
                    if (requestGeneration == generation) {
                        record("native-failed", mapOf("error" to errorDetails(error)))
                    }
                    busy = false
                    result.error("detect_failed", error.javaClass.simpleName, null)
                }
            }
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        detached = true
        applicationContext = null
        channel?.setMethodCallHandler(null)
        channel = null
        generation++
        resetPending = true
        if (!busy) closeModels()
        // ML Kit still owns its input until completion; its executor must remain
        // available for that callback. An idle executor is shut down immediately.
        if (!busy) executor.shutdown()
        record("plugin-detached")
        diagnosticExecutor.shutdown()
    }
}
