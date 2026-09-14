/**
 * This file is a part of media_kit (https://github.com/media-kit/media_kit).
 */
package com.alexmercerind.media_kit_video;

import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.PorterDuff;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;
import android.view.Surface;

import java.lang.reflect.Method;
import java.util.HashMap;
import java.util.Locale;

import io.flutter.plugin.common.MethodChannel;
import io.flutter.view.TextureRegistry;

public class VideoOutput {
    static final String SURFACE_TEXTURE = "surface-texture";
    static final String SURFACE_PRODUCER = "surface-producer";

    public long id = 0;
    public long wid = 0;

    private Surface surface;
    private final TextureRegistry.SurfaceTextureEntry surfaceTextureEntry;
    private final TextureRegistry.SurfaceProducer surfaceProducer;
    private final String backend;
    private final boolean diagnostics;

    private boolean disposed;
    private final Method newGlobalObjectRef;
    private final Method deleteGlobalObjectRef;
    private boolean waitUntilFirstFrameRenderedNotify;
    private long surfaceGeneration;
    private int surfaceWidth;
    private int surfaceHeight;

    private final long handle;
    private final MethodChannel channelReference;
    private final Object lock = new Object();

    VideoOutput(
            long handle,
            MethodChannel channelReference,
            TextureRegistry textureRegistryReference,
            String backend,
            boolean diagnostics
    ) {
        this.handle = handle;
        this.channelReference = channelReference;
        this.backend = backend;
        this.diagnostics = diagnostics;
        try {
            waitUntilFirstFrameRenderedNotify = false;
            Class<?> mediaKitAndroidHelperClass = Class.forName("com.alexmercerind.mediakitandroidhelper.MediaKitAndroidHelper");
            newGlobalObjectRef = mediaKitAndroidHelperClass.getDeclaredMethod("newGlobalObjectRef", Object.class);
            deleteGlobalObjectRef = mediaKitAndroidHelperClass.getDeclaredMethod("deleteGlobalObjectRef", long.class);
            newGlobalObjectRef.setAccessible(true);
            deleteGlobalObjectRef.setAccessible(true);
        } catch (Throwable e) {
            Log.i("media_kit", "package:media_kit_libs_android_video missing. Make sure you have added it to pubspec.yaml.");
            throw new RuntimeException("Failed to initialize com.alexmercerind.media_kit_video.VideoOutput.", e);
        }

        if (SURFACE_PRODUCER.equals(backend)) {
            surfaceTextureEntry = null;
            surfaceProducer = textureRegistryReference.createSurfaceProducer(
                    TextureRegistry.SurfaceLifecycle.manual
            );
            id = surfaceProducer.id();
        } else if (SURFACE_TEXTURE.equals(backend)) {
            surfaceProducer = null;
            surfaceTextureEntry = textureRegistryReference.createSurfaceTexture();
            id = surfaceTextureEntry.id();
            installFirstFrameListener(surfaceTextureEntry);
        } else {
            throw new IllegalArgumentException("Unsupported Android video output backend: " + backend);
        }

        log("created", String.format(Locale.ENGLISH, "id=%d", id));
    }

    private void installFirstFrameListener(TextureRegistry.SurfaceTextureEntry entry) {
        final Handler mainHandler = new Handler(Looper.getMainLooper());
        entry.setOnFrameConsumedListener(() -> {
            synchronized (lock) {
                if (disposed || waitUntilFirstFrameRenderedNotify) return;
                waitUntilFirstFrameRenderedNotify = true;
            }
            mainHandler.post(() -> {
                synchronized (lock) {
                    if (disposed) return;
                    final HashMap<String, Object> data = new HashMap<>();
                    data.put("handle", handle);
                    channelReference.invokeMethod("VideoOutput.WaitUntilFirstFrameRenderedNotify", data);
                }
            });
        });
    }

    public void dispose() {
        final long widToDelete;
        synchronized (lock) {
            if (disposed) return;
            disposed = true;
            widToDelete = wid;
            wid = 0;
            if (surfaceTextureEntry != null) {
                surfaceTextureEntry.setOnFrameConsumedListener(null);
                surfaceTextureEntry.release();
                if (surface != null) {
                    surface.release();
                }
            } else if (surfaceProducer != null) {
                deleteGlobalReference(widToDelete);
                surfaceProducer.release();
            }
            surface = null;
            log("disposed", String.format(Locale.ENGLISH, "generation=%d", surfaceGeneration));
        }

        if (surfaceTextureEntry != null && widToDelete != 0) {
            final Handler handler = new Handler(Looper.getMainLooper());
            handler.postDelayed(() -> deleteGlobalReference(widToDelete), 5000);
        }
    }

    public SurfaceState createSurface(boolean forceNew) {
        synchronized (lock) {
            ensureActive();
            final Surface nextSurface;
            if (surfaceProducer != null) {
                nextSurface = forceNew
                        ? surfaceProducer.getForcedNewSurface()
                        : surfaceProducer.getSurface();
            } else {
                if (surface != null) {
                    clearSurface();
                }
                nextSurface = new Surface(surfaceTextureEntry.surfaceTexture());
            }
            replaceSurfaceReference(nextSurface, surfaceTextureEntry != null);
            return state();
        }
    }

    public SurfaceState setSurfaceProducerSize(int width, int height) {
        synchronized (lock) {
            ensureActive();
            if (surfaceProducer == null) {
                throw new IllegalStateException("SurfaceProducer size requested for " + backend);
            }
            if (width <= 0 || height <= 0) {
                throw new IllegalArgumentException("SurfaceProducer size must be positive.");
            }
            if (surfaceWidth == width && surfaceHeight == height && wid != 0) {
                log("size-reused", String.format(Locale.ENGLISH, "generation=%d size=%dx%d", surfaceGeneration, width, height));
                return state();
            }

            surfaceProducer.setSize(width, height);
            final Surface nextSurface = surfaceProducer.getSurface();
            replaceSurfaceReference(nextSurface, false);
            surfaceWidth = width;
            surfaceHeight = height;
            log("size-updated", String.format(Locale.ENGLISH, "generation=%d size=%dx%d", surfaceGeneration, width, height));
            return state();
        }
    }

    public void setSurfaceTextureSize(int width, int height) {
        synchronized (lock) {
            ensureActive();
            if (surfaceTextureEntry == null) {
                throw new IllegalStateException("SurfaceTexture size requested for " + backend);
            }
            surfaceTextureEntry.surfaceTexture().setDefaultBufferSize(width, height);
            surfaceWidth = width;
            surfaceHeight = height;
        }
    }

    private void replaceSurfaceReference(Surface nextSurface, boolean releasePreviousSurface) {
        if (nextSurface == null || !nextSurface.isValid()) {
            throw new IllegalStateException("Android video output returned an invalid Surface.");
        }
        final long previousWid = wid;
        final Surface previousSurface = surface;
        try {
            final long nextWid = (long) newGlobalObjectRef.invoke(null, nextSurface);
            if (nextWid == 0) {
                throw new IllegalStateException("Failed to create a JNI reference for the video Surface.");
            }
            surface = nextSurface;
            wid = nextWid;
            surfaceGeneration++;
            deleteGlobalReference(previousWid);
            if (releasePreviousSurface && previousSurface != null) {
                previousSurface.release();
            }
            log("surface-replaced", String.format(Locale.ENGLISH, "generation=%d wid=%d", surfaceGeneration, wid));
        } catch (RuntimeException e) {
            throw e;
        } catch (Throwable e) {
            throw new RuntimeException("Failed to replace Android video Surface.", e);
        }
    }

    private void deleteGlobalReference(long reference) {
        if (reference == 0) return;
        try {
            deleteGlobalObjectRef.invoke(null, reference);
            log("jni-reference-released", String.format(Locale.ENGLISH, "wid=%d", reference));
        } catch (Throwable e) {
            Log.e("media_kit", "Failed to release Android video Surface JNI reference.", e);
        }
    }

    private void clearSurface() {
        if (surface == null || !surface.isValid()) return;
        try {
            final Canvas canvas = surface.lockCanvas(null);
            canvas.drawColor(Color.TRANSPARENT, PorterDuff.Mode.CLEAR);
            surface.unlockCanvasAndPost(canvas);
        } catch (Throwable e) {
            Log.w("media_kit", "Failed to clear previous SurfaceTexture surface.", e);
        }
    }

    private void ensureActive() {
        if (disposed) {
            throw new IllegalStateException("VideoOutput is disposed.");
        }
    }

    private SurfaceState state() {
        return new SurfaceState(wid, surfaceGeneration, surfaceWidth, surfaceHeight);
    }

    private void log(String event, String details) {
        if (!diagnostics) return;
        Log.i(
                "media_kit_surface_diag",
                String.format(Locale.ENGLISH, "backend=%s handle=%d event=%s %s", backend, handle, event, details)
        );
    }

    static final class SurfaceState {
        final long wid;
        final long generation;
        final int width;
        final int height;

        SurfaceState(long wid, long generation, int width, int height) {
            this.wid = wid;
            this.generation = generation;
            this.width = width;
            this.height = height;
        }
    }
}
