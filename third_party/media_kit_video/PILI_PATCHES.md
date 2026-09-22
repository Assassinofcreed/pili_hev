# 本地修改

来源：My-Responsitories/media-kit，native 分支，提交
`73771ec38176be2d984a3049c28177bce23b54a0` 的 media_kit_video。
保留各平台运行源码及 MIT LICENSE，未复制示例与开发用依赖覆盖。

Android VideoOutput 保留 Flutter 注册的 SurfaceTexture 新帧监听器，
改由 OnFrameConsumedListener 通知首帧，并回到主线程调用 MethodChannel。
原实现替换监听器，只调用 markTextureFrameAvailable，绕过了 Flutter
SurfaceTextureWrapper.markDirty，导致启用纹理复用后无法获得新帧。

SimpleVideo 增加默认 false 的 freeze 参数，布局和监听逻辑保持原样。
应用的无缝转场在到达后先在截图背后挂载播放器，再等待消费首帧，
避免“等待首帧后才挂载、挂载后才能消费首帧”的相互等待。

配套 SDK 为 Flutter 3.47.4。2026-09-07 用户要求先提供非测试 APK，
Android Liquid 日常构建默认启用视频纹理复用，不显示诊断开关或采集帧数据。
诊断构建仍可在同一页面切换原路径与纹理复用；标准版及其他平台不启用。
完整的播放、暂停跳转、尺寸变化与流畅度验收尚待补齐；后续升级 Flutter
需重新检查 SurfaceTexture::Paint 的新帧判断及真机连续更新，不能假定其他
引擎版本或纹理后端具有相同 freeze 行为。
