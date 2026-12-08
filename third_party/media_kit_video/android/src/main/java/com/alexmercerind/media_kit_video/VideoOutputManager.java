/**
 * This file is a part of media_kit (https://github.com/media-kit/media-kit).
 * <p>
 * Copyright © 2021 & onwards, Hitesh Kumar Saini <saini123hitesh@gmail.com>.
 * All rights reserved.
 * Use of this source code is governed by MIT license that can be found in the LICENSE file.
 */
package com.alexmercerind.media_kit_video;

import android.util.Log;

import java.util.HashMap;
import java.util.Locale;
import java.util.Objects;

import io.flutter.plugin.common.MethodChannel;
import io.flutter.view.TextureRegistry;

public class VideoOutputManager {
    private final HashMap<Long, VideoOutput> videoOutputs = new HashMap<>();
    private final MethodChannel channelReference;
    private final TextureRegistry textureRegistryReference;
    private final Object lock = new Object();

    VideoOutputManager(MethodChannel channelReference, TextureRegistry textureRegistryReference) {
        this.channelReference = channelReference;
        this.textureRegistryReference = textureRegistryReference;
    }

    public VideoOutput create(long handle, String backend, boolean diagnostics) {
        synchronized (lock) {
            Log.i("media_kit", String.format(Locale.ENGLISH, "com.alexmercerind.media_kit_video.VideoOutputManager.create: %d", handle));
            if (!videoOutputs.containsKey(handle)) {
                final VideoOutput videoOutput = new VideoOutput(
                        handle,
                        channelReference,
                        textureRegistryReference,
                        backend,
                        diagnostics
                );
                videoOutputs.put(handle, videoOutput);
            }
            return videoOutputs.get(handle);
        }
    }

    public void captureFrame(long handle, MethodChannel.Result result) {
        synchronized (lock) {
            final VideoOutput output = videoOutputs.get(handle);
            if (output == null) {
                result.error("capture_unavailable", "Video output is disposed", null);
                return;
            }
            output.captureFrame(result);
        }
    }

    public void captureBitmap(long handle, VideoOutput.FrameCallback callback) {
        captureBitmap(handle, 640, callback);
    }

    public void captureBitmap(long handle, int maxDimension, VideoOutput.FrameCallback callback) {
        synchronized (lock) {
            final VideoOutput output = videoOutputs.get(handle);
            if (output == null) callback.error("Video output is disposed");
            else output.captureBitmap(maxDimension, callback);
        }
    }

    public void dispose(long handle) {
        synchronized (lock) {
            Log.i("media_kit", String.format(Locale.ENGLISH, "com.alexmercerind.media_kit_video.VideoOutputManager.dispose: %d", handle));
            if (videoOutputs.containsKey(handle)) {
                Objects.requireNonNull(videoOutputs.get(handle)).dispose();
                videoOutputs.remove(handle);
            }
        }
    }

    public VideoOutput.SurfaceState createSurface(long handle, boolean forceNew) {
        synchronized (lock) {
            Log.i("media_kit", String.format(Locale.ENGLISH, "com.alexmercerind.media_kit_video.VideoOutputManager.createSurface: %d", handle));
            if (videoOutputs.containsKey(handle)) {
                return Objects.requireNonNull(videoOutputs.get(handle)).createSurface(forceNew);
            }
            return null;
        }
    }

    public VideoOutput.SurfaceState setSurfaceProducerSize(long handle, int width, int height) {
        synchronized (lock) {
            Log.i("media_kit", String.format(Locale.ENGLISH, "com.alexmercerind.media_kit_video.VideoOutputManager.setSurfaceProducerSize: %d %d %d", handle, width, height));
            if (videoOutputs.containsKey(handle)) {
                return Objects.requireNonNull(videoOutputs.get(handle)).setSurfaceProducerSize(width, height);
            }
            return null;
        }
    }

    public void setSurfaceTextureSize(long handle, int width, int height) {
        synchronized (lock) {
            Log.i("media_kit", String.format(Locale.ENGLISH, "com.alexmercerind.media_kit_video.VideoOutputManager.setSurfaceTextureSize: %d %d %d", handle, width, height));
            if (videoOutputs.containsKey(handle)) {
                Objects.requireNonNull(videoOutputs.get(handle)).setSurfaceTextureSize(width, height);
            }
        }
    }
}
