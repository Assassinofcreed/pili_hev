/**
 * This file is a part of media_kit (https://github.com/media-kit/media-kit).
 * <p>
 * Copyright © 2021 & onwards, Hitesh Kumar Saini <saini123hitesh@gmail.com>.
 * All rights reserved.
 * Use of this source code is governed by MIT license that can be found in the LICENSE file.
 */
package com.alexmercerind.media_kit_video;

import android.app.Activity;

import androidx.annotation.NonNull;

import java.util.HashMap;
import java.util.Objects;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.embedding.engine.plugins.activity.ActivityAware;
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.MethodChannel.MethodCallHandler;
import io.flutter.plugin.common.MethodChannel.Result;
import io.flutter.view.TextureRegistry;

/**
 * MediaKitVideoPlugin
 */
public class MediaKitVideoPlugin implements FlutterPlugin, MethodCallHandler, ActivityAware {
    public static Activity activity;
    private MethodChannel channel;
    private TextureRegistry textureRegistry;
    private VideoOutputManager videoOutputManager;
    private final Object lock = new Object();

    public void captureVideoFrame(long handle, VideoOutput.FrameCallback callback) {
        captureVideoFrame(handle, 640, callback);
    }

    public void captureVideoFrame(long handle, int maxDimension, VideoOutput.FrameCallback callback) {
        synchronized (lock) {
            if (videoOutputManager == null) callback.error("Video output manager is not ready");
            else videoOutputManager.captureBitmap(handle, maxDimension, callback);
        }
    }

    @Override
    public void onAttachedToActivity(@NonNull ActivityPluginBinding activityPluginBinding) {
        synchronized (lock) {
            MediaKitVideoPlugin.activity = activityPluginBinding.getActivity();

            if (videoOutputManager == null) {
                if (MediaKitVideoPlugin.activity != null && channel != null && textureRegistry != null) {
                    videoOutputManager = new VideoOutputManager(channel, textureRegistry);
                    lock.notifyAll();
                }
            }
        }
    }

    @Override
    public void onReattachedToActivityForConfigChanges(@NonNull ActivityPluginBinding activityPluginBinding) {
        synchronized (lock) {
            MediaKitVideoPlugin.activity = activityPluginBinding.getActivity();

            if (videoOutputManager == null) {
                if (MediaKitVideoPlugin.activity != null && channel != null && textureRegistry != null) {
                    videoOutputManager = new VideoOutputManager(channel, textureRegistry);
                    lock.notifyAll();
                }
            }
        }
    }

    @Override
    public void onDetachedFromActivityForConfigChanges() {
    }

    @Override
    public void onDetachedFromActivity() {
    }

    @Override
    public void onAttachedToEngine(@NonNull FlutterPluginBinding flutterPluginBinding) {
        synchronized (lock) {
            channel = new MethodChannel(flutterPluginBinding.getBinaryMessenger(), "com.alexmercerind/media_kit_video");
            textureRegistry = flutterPluginBinding.getTextureRegistry();

            channel.setMethodCallHandler(this);

            if (videoOutputManager == null) {
                if (MediaKitVideoPlugin.activity != null && channel != null && textureRegistry != null) {
                    videoOutputManager = new VideoOutputManager(channel, textureRegistry);
                    lock.notifyAll();
                }
            }
        }
    }

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull Result result) {
        synchronized (lock) {
            while (videoOutputManager == null) {
                try {
                    lock.wait();
                } catch (InterruptedException e) {
                    throw new RuntimeException(e);
                }
            }
            switch (call.method) {
                case "VideoOutputManager.CaptureFrame": {
                    final String handle = call.argument("handle");
                    if (handle == null) {
                        result.error("capture_unavailable", "Missing video handle", null);
                    } else {
                        videoOutputManager.captureFrame(Long.parseLong(handle), result);
                    }
                    break;
                }
                case "VideoOutputManager.Create": {
                    final String handle = call.argument("handle");
                    final String backend = call.argument("backend");
                    final Boolean diagnostics = call.argument("diagnostics");
                    if (handle != null) {
                        final VideoOutput videoOutput = videoOutputManager.create(
                                Long.parseLong(handle),
                                Objects.requireNonNull(backend),
                                Boolean.TRUE.equals(diagnostics)
                        );
                        final HashMap<String, Long> data = new HashMap<>();
                        data.put("id", videoOutput.id);
                        result.success(data);
                    } else {
                        result.success(null);
                    }
                    break;
                }
                case "VideoOutputManager.CreateSurface": {
                    final String handle = call.argument("handle");
                    final Boolean forceNew = call.argument("forceNew");
                    if (handle != null) {
                        result.success(surfaceStateToMap(videoOutputManager.createSurface(
                                Long.parseLong(handle),
                                Boolean.TRUE.equals(forceNew)
                        )));
                    } else {
                        result.success(null);
                    }
                    break;
                }
                case "VideoOutputManager.SetSurfaceProducerSize": {
                    final String handle = call.argument("handle");
                    final String width = call.argument("width");
                    final String height = call.argument("height");
                    if (handle != null) {
                        result.success(surfaceStateToMap(videoOutputManager.setSurfaceProducerSize(
                                Long.parseLong(handle),
                                Integer.parseInt(Objects.requireNonNull(width)),
                                Integer.parseInt(Objects.requireNonNull(height))
                        )));
                    } else {
                        result.success(null);
                    }
                    break;
                }
                case "VideoOutputManager.SetSurfaceTextureSize": {
                    final String handle = call.argument("handle");
                    final String width = call.argument("width");
                    final String height = call.argument("height");
                    if (handle != null) {
                        videoOutputManager.setSurfaceTextureSize(
                                Long.parseLong(handle),
                                Integer.parseInt(Objects.requireNonNull(width)),
                                Integer.parseInt(Objects.requireNonNull(height))
                        );
                    }
                    result.success(null);
                    break;
                }
                case "VideoOutputManager.Dispose": {
                    final String handle = call.argument("handle");
                    if (handle != null) {
                        videoOutputManager.dispose(Long.parseLong(handle));
                    }
                    result.success(null);
                    break;
                }
                case "Utils.IsEmulator": {
                    result.success(Utils.isEmulator());
                    break;
                }
                default: {
                    result.notImplemented();
                    break;
                }
            }
        }
    }

    @Override
    public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
        channel.setMethodCallHandler(null);
    }

    private HashMap<String, Long> surfaceStateToMap(VideoOutput.SurfaceState state) {
        if (state == null) return null;
        final HashMap<String, Long> data = new HashMap<>();
        data.put("wid", state.wid);
        data.put("generation", state.generation);
        data.put("width", (long) state.width);
        data.put("height", (long) state.height);
        return data;
    }
}
