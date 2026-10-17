# 本地定制变更

本文件记录基于原始仓库 `bggRGjQaUbCoE/PiliPlus` 的私有本地定制。不得向任何远程仓库推送。

## 2026-10-08 - PiliPlus 2.1.6 未提交合并

- 固定合入正式版 `4ed5968f37af8b4aa7e0f13178cb8d8c2f86defc`，不包含发布后的 main 提交。执行时的本地 HEAD 为 `481d56d7ed704b170d7a19378c483d1cafce68df`；此前未提交的“稍后再看”修复已在该提交中，完整保留。
- 使用无提交三方合并，保留当前分支与 HEAD；合并索引已解决冲突，保留 `MERGE_HEAD` 待用户提交。未创建提交、分支，未推送或发布。原始源码、索引、工作区差异、测试和旧 APK 保存在工作区外的 `piliplus-2.1.6-sync-20261008-481d56d7e` 临时备份目录。
- 冲突处理同时保留上游图片弹窗路由、下载操作 mixin、PlayerBar 左右插槽、音频会话播放归属与番剧分季面板，以及本地封面长按、下载搜索控制器隔离、Liquid 安全区、无缝截图延迟挂载和“稍后再看”一致性回调。复制/移动资源同时采用上游去重，保留本地选择快照和忙碌状态控制。
- Material UI 更新到校验过 SHA-256 的 1.5.0 发布源码，并应用 2.1.6 的 9 项 Android Material 补丁，再以三方比较迁移当前 Surface hook、进度条和标签页补丁。`media_kit_video` 更新到上游锁定的 `fd8421d21eade4d6d12de137fa7df902fec20292`，保留 Android 首帧、纹理复用、Surface 协调和 SimpleVideo freeze 补丁；其余本地路径覆盖保持有效。
- 独立工具链为 `D:\SDK\flutter-3.47.6`（官方标签 `5fc346839b5d0eef006ed8404392afb4dfae428d`）、Dart 3.13.5、JDK 21。25 项 Flutter Android 补丁逐项检查后应用；没有运行修改全局 Git 配置的旧补丁脚本，没有覆盖 Flutter 3.47.4。正式构建辅助脚本默认 SDK 同步更新到 3.47.6，PowerShell 语法检查通过；本次未提交候选使用显式构建参数。
- 候选包通过构建参数使用 `2.1.6-local-481d56d7e-dirty` / 358，启用 `pili.liquid=true`，保留 `com.example.piliplus` 身份及原签名；源码版本保持 `2.1.6+1`，候选的未提交状态单独标记。

### Validation

- 应用 `lib` 静态分析通过：0 error、0 warning，36 条既有 info。19 个有效测试文件共 166 项通过，覆盖删除一致性、分页、旧请求隔离、多选、搜索状态、滚动位置、动态页旋转、嵌套返回、Liquid、Surface 交接、无缝转场和 SponsorBlock。
- 现有孤立诊断测试 `test/services/rotation_diagnostics_analyzer_test.dart` 引用不存在的实现，保留原文件并排除执行；其他现存有效测试均执行。原测试内容已按备份哈希核对未改变。
- `.patch` 文件保留合法的空白上下文行，通过 `.gitattributes` 仅关闭其行尾空白检查；普通源码空白检查继续有效，工作区及合并索引差异检查通过。
- ARM64 Release 构建成功（547.4 秒）；APK 为 `com.example.piliplus`、`2.1.6-local-481d56d7e-dirty` / 358，仅包含 `arm64-v8a`。验证 V2 签名与原证书一致，Release Manifest 启用 Impeller、不强制渲染后端、不可调试。交付包 24,706,288 字节，SHA-256 `2BA44AAACE3105B0F27D2308C2D287F66DE0958476648F9F7877247A4D98BAEA`，存放在 `dist/`，附同名校验说明。
- 设备连接后，在 PLK110（`3B15AX00SSE00000`）核验原安装版本 `2.1.4-af26290e0` / 276 和签名，备份原 APK，再通过 `adb install -r` 保留数据覆盖安装成功。设备上的版本已更新为候选版本 / 358，安装文件 SHA-256 与交付包一致。未启动应用；播放器连续性、Liquid 视觉及真实删除流程仍需人工验收。

## 2026-09-22 - PiliPlus 2.1.4 / Flutter 3.47.4 正式版迁移

- 上游基线为正式版 `ce17223a8d71338d0c452a05f8fc55e86a3bba64`（`2.1.4+1`）。迁移前本地头 `a0d6313389f8d1ee4dff6d744bc13dfe5bc6b98a` 保存在 `backup/local-piliplus-before-20260922-2.1.4-sync`；迁移从上游基线重新建立，没有合入该版本之后的 main 提交。
- 本地功能按功能组重放并完成语义合并：预测返回和设置导入导出、高级弹幕跨分段合并、可配置六入口导航与刷新/回顶、封面长按和无缝路由、SponsorBlock、Liquid 主界面、全屏动画、统一视频绘制及显式诊断入口均保留。弹幕同时采用 2.1.4 的账户/并发调整，主导航与“我的”页面同时保留上游状态修复。
- 依赖补丁迁至 2.1.4 对应基线：GetX `3e65da893d9736135b2631a39e46c8f5388c2536`、Material UI 1.2.0、media-kit `73771ec38176be2d984a3049c28177bce23b54a0`；根锁文件重新解析到本地 `canvas_danmaku`、GetX、Material UI 和 `media_kit_video`，其余 media-kit 子包锁定同一上游修订。Material UI 保留 Surface hook，media-kit 保留首帧通知、纹理复用、Surface 协调及 freeze 修复。
- AndroidHelper 采用 2.1.4 的 URL/domain 接口；Dart 绑定使用 jnigen 1.0.0 重新生成并逐项核对 Java 静态 API。构建工具统一使用隔离的 `D:\SDK\flutter-3.47.4`、Dart 3.13.3、JDK 21 与 `D:\SDK\p47cache`，24 个 Flutter Android 补丁先检查后应用，未运行会修改全局状态的旧补丁脚本。
- 正式构建脚本从 `pubspec.yaml` 和 Git 自动计算 `2.1.4-<SHA>+<提交数>`，同步写入 APK 的 `versionName`、`versionCode` 和 `pili_release.json`，并拒绝诊断参数。Liquid 能力从本次迁移起归入普通版本迭代：`pili.liquid=true` 仅保留为内部功能构建开关，对外统一使用显示名 `PiliPlus`、包名 `com.example.piliplus`、普通深链和快捷方式身份；同名 `.txt` 记录 SHA-256、引擎、证书和构建约束。

### Validation

- `pub get` 成功；应用 `lib` 静态检查退出码为 0（0 error、0 warning，36 条既有 info）。全工作区自动发现会额外读到被 `.gitignore` 排除的 `test/services/rotation_diagnostics_analyzer_test.dart`；该旧诊断文件引用一个在当前和迁移前 Git 历史中均不存在的实现，因此全项目 analyze/无参数 test 会报告该单一孤立材料，文件按“不清理诊断材料”的边界保留。
- 排除上述不可加载的孤立文件后，工作区现有七个可运行测试在普通参数和仅 `pili.liquid=true` 下各通过 94 项，覆盖 Surface 交接、Liquid 控件/导航、无缝转场、SponsorBlock、全屏绘制和账户删除竞态。
- 标准 `com.example.piliplus` ARM64 Release 构建成功，包内版本为 `2.1.4(1)`，仅包含 `arm64-v8a`，V2 签名验证通过。身份统一前的 Liquid 候选构建也成功；按用户验收决定统一身份后，正式脚本改为校验普通包名、Git 派生版本、ABI、Release/Impeller Manifest、V2 证书和 SHA-256，最终提交后重新生成同规则命名的唯一交付 APK。
- 本次未推送、未发布、未创建 PR。设备上线前保留登录、动态、搜索、六入口导航、弹幕、SponsorBlock、清晰度、倍速、拖动、旋转、全屏、画中画、无缝转场及 Liquid 黑场/卡帧的真机验收。

## 2026-08-30 - PiliPlus 2.1.2 / Flutter 3.47.2 最新上游迁移

- 上游基线：`44680b8a486a0518f366a2c9bff6242506cf8783`（`upstream/main`，`2.1.2+1`）。迁移前本地头 `3bbe37d7322d8b8abc48a3a9261702768b5d9b99` 已保存在 `backup/local-piliplus-before-20260830-sync`；迁移工作在 `codex/piliplus-upstream-sync-20260830` 上从最新上游重新建立。
- 2.1.1 基线后的 13 个本地提交按原顺序全部重放，保留文件选择器兼容、预测返回与设置迁移、高级弹幕合并、可配置导航、封面操作与无缝视频路由、横屏播放转场、主标签标题对齐及 SponsorBlock 缩略图标记。
- 冲突按最新上游结构逐项迁移：动态页刷新保留新上游的空控制器安全回退，主导航保留上游 Command+R 入口与本地默认页校验，图片保存同时保留桌面复制 URL 与本地长按操作，视频页同时保留最新版 `media_kit_video` 和 Material UI 接口。
- Android 文档 Provider authority 改为 `${applicationId}.MTDataFilesProvider`，避免生产、`.dev` 与 `.debug` 变体共存时使用同一个固定 authority；本次生产 APK 已验证展开为 `com.example.piliplus.MTDataFilesProvider`。
- `canvas_danmaku` 跟进上游锁定的 `275046d8647a6ec7961fd7fc0dfc7376cb415087` 字体族传递修复，同时保留逐条 `fontSize`、`countPosition` 和合并数量标记渲染扩展。GetX 仍基于上游锁定的 `12c9d4d1517186390e92f86063369f4a26d01fdb`；根项目继续将两者指向可追踪的 `third_party/` 源码。
- 工具链使用独立的 `D:\SDK\flutter-3.47.2`（Flutter 3.47.2、Dart 3.13.2）与 `D:\SDK\p47cache`。24 个 Flutter Android 补丁和 9 个 Material UI Android 补丁均先检查再逐项应用；旧 `D:\SDK\flutter-3.47.1` 及其现有补丁未被改动。

### Validation

- `flutter pub get` 成功且 `pubspec.lock` 内容未变化；本次迁移涉及的 Dart 文件 formatter 复检通过；工作树 `git diff --check` 通过。
- `flutter analyze --no-pub --no-fatal-infos` 通过：0 error、0 warning，保留 42 条上游/依赖 info。
- `seamless_video_transition_test.dart` 与 `sponsor_block_label_test.dart` 共 9 个回归用例全部通过。
- Android ARM64 Release/AOT 构建使用 Flutter 3.47.2、JDK 21 和 `--split-per-abi --no-pub --android-project-arg kotlin.incremental=false`，817.4 秒成功。APK 为 `com.example.piliplus`、`2.1.2(1)`、仅含 `arm64-v8a`，并通过 Android build-tools 37.0.0 APK Signature Scheme v2 校验；当前项目 Release 配置使用 Android Debug 证书（证书 SHA-256 `5130F087BACCC61838D5EFA4C8CC302DA1D71DC6FBC56514854044810C510815`）。
- `app-arm64-v8a-release.apk`：24,344,885 字节，SHA-256 `79493282FABC9865ED4D1427189F7BF752A4F9673CF55EBAE3F70E3DCC604ADD`。
- 构建时没有 ADB 设备在线，因此本轮未安装 APK；导航、弹幕、播放器转场和 SponsorBlock 标记仍需真机视觉验收。本次没有推送、发布或创建 PR。

## 2026-08-23 - PiliPlus 2.1.1 / Flutter 3.47.1 最新上游迁移

- 上游基线：`edd60d635035f556eefaeb6fa61819e6dab6fb4b`（`upstream/main`，`2.1.1+1`）。迁移前本地头 `c205a2892` 已保存在 `backup/local-piliplus-before-20260823-sync`，迁移工作在 `codex/piliplus-upstream-sync-20260823` 上从最新上游重新建立，没有把旧聚合历史直接合并进来。
- 本地功能按原有小提交顺序重新迁移：预测返回与设置导入导出、高级弹幕合并、可配置主导航、封面长按、无缝视频路由、横屏/全屏转场与隐藏路由 Overlay 清理均保留。旧验证文档提交未重放，本节以本次真实验收结果替代。
- 直接采用最新上游播放器修复：多段 EDL 已移除 `!no_clip`；PBP 接口同时兼容 `modules[0].params.data` 与旧响应。迁移前的 `c205a2892` 与上游 PBP 修复目标内容一致，因此没有重复应用。
- 工具链：使用独立的 `D:\SDK\flutter-3.47.1`（Flutter 3.47.1、Dart 3.13.1）和 `D:\SDK\p47cache`；旧 Flutter SDK 未被覆盖。Flutter SDK common/Android 补丁与 `material_ui` Android 补丁先在临时副本逐项 `git apply --check`，再应用到专用环境；没有直接运行会修改全局 Git 配置和共享 Pub cache 的 `lib/scripts/patch.ps1`。

### Vendored dependency baselines

- GetX 4.7.2 从旧基线 `388fcb22ef24ac0a693949148d29fa6b4922159f` 更新到 PiliPlus 锁定的 `12c9d4d1517186390e92f86063369f4a26d01fdb`。同步 Material/Cupertino UI 类型、新版路由实现和 `Transition.sharedAxis`，同时保留本地 `Transition.native` 向当前 `PageTransitionsTheme` 委托的预测返回桥接。
- `canvas_danmaku` 0.2.6 从 `697d4516df2fc3ba7417c7ce9aba079d34ba13e5` 更新到 `e536328be8cf7e7683690d8848261767d77e559a`。同步 Material UI 导入并加入 `_notifier.dispose()` 生命周期修复，同时保留逐条 `fontSize`、`countPosition` 和合并数量标记渲染扩展。
- 根项目继续只把 GetX 与 `canvas_danmaku` 指向 `third_party/` 的可追踪本地源码；`flutter pub get` 成功，`pubspec.lock` 内容未变化。

### Validation

- Dart formatter 复检为 0 个需格式化文件；`git diff --check` 通过。`flutter analyze --no-pub --no-fatal-infos` 通过：0 error、0 warning，保留 42 条上游/依赖 info。
- 本地保留的 `test/common/widgets/seamless_video_transition_test.dart` 三个 Widget 回归用例全部通过，覆盖 KeepAlive 重复封面、直接点击来源选择和 Offstage 来源拒绝。
- Android Dev Release/AOT 构建使用 `--split-per-abi --no-pub --android-project-arg dev=1 --android-project-arg kotlin.incremental=false`，825.4 秒成功。三个 APK 均通过 Android build-tools 37.0.0 `apksigner verify` 的 v2 签名校验，包名为 `com.example.piliplus.dev`，使用 Android Debug 证书，仅用于构建验收：
  - `app-arm64-v8a-release.apk`：24,295,335 字节，SHA-256 `6625C057A596A7B3CA4300FACA16D5C3A494B54D64B4116B6D51B5649228681F`
  - `app-armeabi-v7a-release.apk`：24,190,841 字节，SHA-256 `8116E4D2C40F1317508FA69179342558024725A85B139414E0B98F1AC7263FE9`
  - `app-x86_64-release.apk`：25,207,922 字节，SHA-256 `0D254232F477A0A084A678AC1DC1204A1CD56B89C88BCE24E5BB98755F542590`
- 本次没有推送、发布或安装 APK。Material UI、共享轴/预测返回、六入口导航、高级弹幕和横屏/全屏连续性仍需真机视觉验收。

## 2026-08-15 - PiliPlus 3.47 clean upstream migration baseline

- Upstream baseline: `71ed689a259cd0e2ff5b482873b63230978fcd71` (`upstream/main`). The previous local head `f91b9e07072fa983a1cae114ad9f2ce8ad48948a` remains preserved by `backup/local-piliplus-before-20260815-sync`.
- Migration branch: `codex/piliplus-upstream-sync-20260815`. The migration starts from the upstream tree and reapplies local behavior in small commits; the old aggregate migration commit is not merged or replayed.
- Toolchain baseline: Flutter 3.47.0 and Microsoft OpenJDK 21.0.12 are installed side by side under `D:\SDK`; Android SDK Platform 37.0 is installed. The existing Flutter SDKs were not overwritten.
- Upstream dependency compatibility: `file_picker` 12 returns `Uri` from `saveFile`. Desktop image/file saving now uses `File.fromUri` or `Uri.toFilePath` at the three affected call sites. This is required for the freshly fetched upstream dependency set to compile and does not change the save-dialog behavior.
- Validation: dependency resolution finished with no tracked lock-file change; application-source analysis has 0 errors and 0 warnings (34 upstream info diagnostics); `git diff --check` passed; `assembleRelease -Pkotlin.incremental=false` succeeded in 4m 3s. APK: 68,052,380 bytes, SHA-256 `7EE78FC2C187C007DE36689A968A9650665F7C6357B8CDAE577AB2DA5894057C`. The non-incremental flag remains necessary for the machine's cross-drive Pub-cache layout.

### Patched dependency overrides

- The upstream dependency versions remain unchanged: `canvas_danmaku` 0.2.6 is based on upstream revision `697d4516df2fc3ba7417c7ce9aba079d34ba13e5`, and GetX 4.7.2 is based on `388fcb22ef24ac0a693949148d29fa6b4922159f`.
- `pubspec.yaml` points only these two packages to tracked sources under `third_party/`. The canvas patch adds optional per-item font sizing and native count-marker placement needed by merged danmaku. The GetX patch delegates `Transition.native` to Flutter's active `PageTransitionsTheme`, which is required by the opt-in predictive-back bridge.
- Analyzer exclusions cover only dependency-owned tests and examples. The application and both dependency `lib` trees were analyzed together with 0 errors and 0 warnings; the remaining 49 diagnostics are info-level findings already present in upstream application or dependency code. `git diff --check` passed.

### Predictive back and settings portability

- Predictive back remains opt-in (`enablePredictiveBack=false`) and is exposed beside the upstream page-transition selector. Android's back-invoked callback is enabled at manifest level, while the predictive transition builder is selected only by the local setting; GetX `Transition.native` uses the tracked dependency bridge from the previous migration commit.
- The custom `PopScopeState` now registers against `ModalRoute.of(context)` during dependency changes instead of assuming the global GetX route is the owning route. This preserves nested-route correctness on the Flutter 3.47 baseline.
- Settings export preserves full local navigation values in `_piliLocalSettings`, while its ordinary `setting` object remains consumable by an unmodified three-tab PiliPlus build. Recognized `localCache` entries are encoded explicitly and merged on import without clearing unrelated cache; exports without either extension remain accepted.
- Files: `android/app/src/main/AndroidManifest.xml`, `lib/common/widgets/flutter/pop_scope.dart`, `lib/pages/setting/models/style_settings.dart`, `lib/utils/storage.dart`, `lib/utils/storage_key.dart`, `lib/utils/storage_pref.dart`, and `lib/utils/theme_utils.dart`.
- Validation: targeted Flutter 3.47 analysis reported no issues for all six touched Dart files; `git diff --check` passed.

### Advanced danmaku merge

- Advanced merge remains disabled by default through the upstream `mergeDanmaku` switch. When enabled, the player queues current segments ahead of prefetches, keeps one merge isolate per danmaku controller, merges across segment boundaries, and falls back to the original sorted segment if worker processing fails.
- The existing local configuration and defaults are retained: 20-second window, pinyin normalization enabled, same-mode matching, subtitle/advanced skipping, configurable edit/cosine thresholds, count-marker placement, and logarithmic merged-item enlargement. Ordinary danmaku continues to use the upstream global font size.
- The tracked `canvas_danmaku` extension renders optional per-item font size and count markers without an extra overlay. The pakku-derived normalization dictionary and its GPL-3.0 notice are bundled under `assets/danmaku_merge/`.
- Files: `lib/pages/danmaku/controller.dart`, `lib/pages/danmaku/view.dart`, `lib/pages/setting/models/extra_settings.dart`, `lib/pages/setting/pages/danmaku_merge_setting.dart`, `lib/utils/danmaku_merge/`, `lib/utils/storage_key.dart`, `lib/utils/storage_pref.dart`, `assets/danmaku_merge/`, and `pubspec.yaml`.
- Validation: Flutter 3.47 targeted analysis of the player integration, settings page, merge implementation, storage accessors, and local canvas library reported no issues; `git diff --check` passed. Runtime weak-network and high-density danmaku verification remains pending on a device.

### Navigation, Dynamics, and Mine customization

- Main navigation keeps the upstream Flutter 3.47 `MainLayout`, native `TabBarView`/`PageView`, patched `NavigationDrawer`, and safe-area handling. Favorites, Watch Later, and History are opt-in destinations alongside the default Home, Dynamics, and Mine entries; invalid or empty stored configuration falls back safely, and at least one destination is required by the editor.
- Switching to Favorites, Watch Later, or History dispatches a page-owned refresh after the active page settles. Repeating the active destination scrolls its current child to the top. Favorites tracks nested PGC/note tabs, and refresh indicators are keyed without replacing the latest upstream PGC and scaffold layouts.
- Dynamic tabs remain selectable and sortable with at least one retained. The publish `+` action is removed while left/right drawer controls remain available. Mine quick actions and content cards remain independently selectable and sortable; an explicitly saved empty list stays empty.
- The Watch Later `播放全部` FAB remains removed. Its latest upstream `SimpleScaffold`, multi-select app bar, search/sort/clear actions, and tab implementation are preserved.
- Horizontal adaptation selects the 130 logical-pixel labeled drawer regardless of the device's tablet classification; the regular rail is constrained to 80 logical pixels. The floating bottom bar compresses destination cells within the safe screen width, including six destinations.
- Main files: `lib/models/common/nav_bar_config.dart`, `lib/models/common/dynamic/dynamics_type.dart`, `lib/models/common/mine_action_type.dart`, `lib/models/common/mine_card_type.dart`, `lib/pages/main/`, `lib/pages/dynamics/`, `lib/pages/mine/`, `lib/pages/fav/`, `lib/pages/later/`, `lib/pages/history/view.dart`, `lib/common/widgets/floating_navigation_bar.dart`, and the bar settings/storage-key files.
- Validation: full Flutter 3.47 analysis of `lib` reported 0 errors and 0 warnings; all 34 remaining info diagnostics are present in the upstream baseline. `git diff --check` passed. Runtime navigation, nested-tab refresh, and empty-selection behavior remain pending on a device.

### Main-tab AppBar alignment and safe-area correction

- Upstream baseline: `71ed689a259cd0e2ff5b482873b63230978fcd71`. Upstream still treats Favorites, Watch Later, and History as standalone routes whose AppBars own the top safe-area inset and do not share one main-navigation title alignment.
- When these pages are mounted as local main-navigation destinations, their AppBars disable their own primary top inset because `MainLayout` already applies the device status-bar padding. This removes the duplicated blank area above the titles, including the oversized Favorites header in landscape tablet mode.
- Favorites, Watch Later, and History use the same left-aligned title baseline with a fixed 24 logical-pixel leading inset when embedded in main navigation. Their different trailing-action widths can no longer shift the titles to different horizontal positions. Standalone Favorites, Watch Later, and History routes retain `primary: true` and their original upstream title spacing, so their status-bar avoidance and route layout remain unchanged. No setting, storage format, list behavior, or global main-page padding is changed.
- Files: `lib/pages/fav/view.dart`, `lib/pages/later/view.dart`, and `lib/pages/history/view.dart`.
- Validation: Flutter 3.47 formatting and targeted analysis of the three adjusted page views reported no issues; `git diff --check` passed. The production ARM64 Release build succeeded with package `com.example.piliplus`, version `2.1.1(1)`, APK Signature Scheme v2, and the same certificate as the retained `2.1.0` production build. APK: `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`, 24,295,351 bytes, SHA-256 `46C3A3B9D7C69B797FAD3B5F15EAD590755E0E498384CFB1668158075A0E0177`. Final title-position visual approval remains pending on a device.

### Cover long-press and seamless video transition

- Long-press-to-Watch-Later remains opt-in (`longPressVideoToView=false`). With a valid `aid` or `bvid`, the existing PiliPlus `UserHttp.toViewLater` path is used; when disabled or no video identifier is available, the latest upstream cover preview/save dialog remains unchanged.
- Seamless transition remains opt-in (`seamlessVideoTransition=false`). The latest upstream video-detail controller, history progress, multi-segment stream handling, playlist data, intro/reply layouts, and player widgets are retained. The local layer only records the pressed visible cover, owns a video-only 400 ms route, defers heavyweight destination content, and hands the snapshot to the real player after first-frame readiness.
- Enter and return use one capped image snapshot and do not add network requests. Missing source, disabled setting, replacement navigation, route lookup failure, or incomplete arguments fall back to the ordinary PiliPlus route. A 15-second destination timeout forces the player/content visible instead of leaving a stale cover.
- Recommendation cards that use the emote image style can explicitly register their cover. Weekly/precious playlist entries now pass the existing cover/title into `PageUtils.toVideoPage`, preserving their upstream playlist arguments.
- Files: `lib/common/widgets/seamless_video_transition.dart`, `lib/common/widgets/image/image_save.dart`, `lib/common/widgets/image/network_img_layer.dart`, `lib/common/widgets/video_card/video_card_v.dart`, `lib/main.dart`, `lib/utils/page_utils.dart`, `lib/pages/video/view.dart`, the two popular-list views, settings models, and storage keys/accessors.
- Validation: Flutter 3.47 targeted analysis of the route coordinator, image source layer, navigation helper, settings, and latest video page reported 0 errors and 0 warnings. The only diagnostic is the upstream `CachedNetworkImage.errorWidget` info already present in the baseline; `git diff --check` passed. Visual enter/return and weak-network fallback still require device verification.

### Landscape playback stability, fullscreen transition, and haptics

- With the upstream horizontal-screen adaptation enabled, initial URL resolution and manual playback no longer consume the automatic-fullscreen flag. The split video, intro, related, reply, and season layout therefore remains visible until the user explicitly enters fullscreen. Disabling horizontal adaptation keeps the upstream auto-fullscreen behavior.
- Landscape fullscreen changes reuse the local 400 ms seamless curve. The real player layout switches once while a temporary `SimpleVideo` layer reuses the live media-kit texture and current zoom matrix between measured source and target rectangles; side panels clip, fade, and contract without rebuilding their controllers.
- Only the current visible route may create the root overlay. Route push, app background, viewport changes, portrait/PiP paths, interruption, and disposal converge on idempotent cleanup; a 700 ms timeout removes a retained overlay if a ticker or post-frame callback is lost.
- `PLVideoPlayer` accepts an optional external `TransformationController`; callers that omit it retain the upstream-owned controller lifecycle. Brightness and volume slide gestures trigger `selectionClick` at 1% and 5% boundaries respectively, only on mobile and only while the existing feedback setting is enabled.
- Files: `lib/pages/video/view.dart`, `lib/plugin/pl_player/view/view.dart`, and `lib/utils/feed_back.dart`.
- Validation: Flutter 3.47 targeted analysis of all three files reported no issues; `git diff --check` passed. Final Release-build and device-validation status is recorded in the migration baseline after integration verification.

## 2026-07-13 - 从 PiliNara 定制迁移至 PiliPlus 2.1.0

- PiliPlus 上游基线：`c1aeaca09e24f67e75685c7744fd1aa0a94b439a`（Release 2.1.0）。
- 本地分支：`local-piliplus`。
- 迁移策略：以 PiliPlus 当前页面、控制器、设置存储和路由为实现基础；不继续合并或参考 PiliNara 的后续代码。PiliPlus 已有能力优先直接复用，只补齐效果差异。
- Git 状态：本次迁移尚未创建本地提交；未推送、未创建 PR。

### 封面长按添加到稍后再看

- 设置：`长按视频封面添加到稍后再看`，持久化键 `longPressVideoToView`，默认关闭。

## 2026-07-13 - Advanced danmaku merge, predictive back, and local-cache import/export

- Upstream baseline: `c1aeaca09e24f67e75685c7744fd1aa0a94b439a` (PiliPlus 2.1.0). No upstream dependency was upgraded.
- Advanced danmaku merge is disabled by default (`mergeDanmaku=false`). When enabled it uses a persistent isolate, pinyin-aware normalization and configurable merge-window, similarity, mode, filtering, and count-marker settings. The pakku-derived normalization assets retain their GPL-3.0 notice in `assets/danmaku_merge/NOTICE.pakku`.
- The current bgg canvas_danmaku source is fixed locally in `third_party/canvas_danmaku` and extended with optional per-item font size plus count-marker placement. Merged danmaku uses the configured logarithmic size; ordinary danmaku keeps the original global size. Count markers are rendered natively as `(N)` at 60% of the merged item's effective font size, with hidden, leading, and trailing placement following the existing setting.
- Predictive back is disabled by default (`enablePredictiveBack=false`) and requires the existing page transition to be `Native`. It enables Android's back-invoked callback and routes GetX native transitions through the active Flutter page-transition theme. GetX 4.7.2 is fixed in `third_party/getx` at the current bgg source revision, with only that transition bridge changed.
- Settings export now includes a `localCache` whitelist (history pause, block/filter lists, and danmaku rules). Import restores only valid recognized entries and merges them without clearing unrelated local cache data; old exports without that section remain accepted.
- Main files: `lib/pages/danmaku/controller.dart`, `lib/pages/danmaku/view.dart`, `lib/utils/danmaku_merge/`, `lib/utils/storage.dart`, `lib/common/widgets/flutter/pop_scope.dart`, `lib/utils/theme_utils.dart`, `android/app/src/main/AndroidManifest.xml`, `third_party/getx/`, `pubspec.yaml`, and `pubspec.lock`.
- Validation: `flutter pub get` succeeded using Flutter 3.44.6; targeted `dart analyze` for the advanced merge, local canvas renderer, and seamless transition page reported no issues; `git diff --check` passed; the seamless-first-frame-gate `assembleRelease "-Pkotlin.incremental=false"` succeeded in 1m 55s. Release APK SHA-256: `128F41AF7B3A24592A3F6A29DFB5F3487516F4C52262DE3589B917651A2EF3CB`. No commit, push, or PR was created.
- 开启后，有 `aid` 或 `bvid` 的视频封面长按调用 PiliPlus 现有 `UserHttp.toViewLater`。
- 关闭或缺少视频 ID 时继续显示 PiliPlus 原始封面预览。
- 补丁：`lib/common/widgets/image/image_save.dart`、`lib/pages/setting/models/extra_settings.dart`、`lib/utils/storage_key.dart`、`lib/utils/storage_pref.dart`。

### 导航定制

- 主 Navbar 在 PiliPlus 原有首页、动态、我的之外，可选择并排序收藏、稍后再看、历史记录；新增入口默认不启用，至少保留一个主入口。
- 默认首页若被隐藏、设置值无效或来自未来版本，安全回退到当前第一个可见入口或首页。
- 浮动 Navbar 会按安全区域和屏幕宽度压缩各目的地，六个入口也不会超出屏幕。
- 收藏、历史、稍后再看复用 PiliPlus 原页面；作为主入口时只调整标题布局。进入或重复点击稍后再看会触发当前分类的原生下拉刷新动画。
- 保留旧定制行为：稍后再看页不显示 `播放全部` 悬浮按钮。
- 动态页标签可选择、隐藏和排序；至少保留一个标签。默认仍是 PiliPlus 的全部、投稿、番剧、专栏、UP 顺序；隐藏默认标签时回退到首个可见标签。保留旧定制行为：移除发布动态 `+` 按钮。
- “我的”页顶部快捷入口可选择和排序下载、历史、订阅、稍后再看、收藏；允许全部隐藏。卡片区可选择和排序历史、收藏、稍后再看，也允许全部隐藏。入口和收藏内容复用 PiliPlus 路由、登录状态和数据控制器。
- 设置编辑器区分“没有保存值”和“用户明确保存空列表”，避免重启后恢复已隐藏项目。
- 补丁：`lib/common/widgets/floating_navigation_bar.dart`、`lib/models/common/nav_bar_config.dart`、`lib/models/common/dynamic/dynamics_type.dart`、`lib/models/common/mine_action_type.dart`、`lib/models/common/mine_card_type.dart`、`lib/pages/main/controller.dart`、`lib/pages/main/view.dart`、`lib/pages/dynamics/controller.dart`、`lib/pages/dynamics/view.dart`、`lib/pages/mine/controller.dart`、`lib/pages/mine/view.dart`、`lib/pages/fav/view.dart`、`lib/pages/history/view.dart`、`lib/pages/later/base_controller.dart`、`lib/pages/later/controller.dart`、`lib/pages/later/child_view.dart`、`lib/pages/later/view.dart`、`lib/pages/setting/models/style_settings.dart`、`lib/pages/setting/pages/bar_set.dart`。

### 无缝视频转场显示层

- 设置：`无缝视频转场`，持久化键 `seamlessVideoTransition`，默认关闭；切换后立即重建可见卡片。
- 开启后，从最近一次点击位置选择 URL 相同且可见的封面，截取已绘制图像作为单次快照，不增加网络请求。
- 使用仅作用于视频页的 400 ms GetX 路由和 Hero 端点；进入和返回都保留共享封面运动，列表重建时可按封面 URL 与原始位置重新绑定来源。
- 显示层交接：封面扩展期间不挂载重型播放器视图；400 ms 后挂载透明播放器；收到播放状态后再等待 96 ms，播放器以 220 ms 淡入，快照以 300 ms 淡出。15 秒无画面时强制显示 PiliPlus 播放器或错误界面。
- 找不到封面、替换路由、关闭设置或参数不完整时，直接回退 PiliPlus 原始路由，不影响普通播放。
- 补丁：`lib/common/widgets/seamless_video_transition.dart`、`lib/common/widgets/image/network_img_layer.dart`、`lib/main.dart`、`lib/utils/page_utils.dart`、`lib/pages/video/view.dart`、`lib/pages/popular_precious/view.dart`、`lib/pages/popular_series/view.dart`、`lib/pages/setting/models/style_settings.dart`。

### 平板导航与播放稳定性

- 开启 PiliPlus 的横屏适配时，主界面固定使用 130 逻辑像素的带标签 `NavigationDrawer`，不再依赖厂商设备是否命中 Flutter 的平板阈值；普通侧栏固定为 80 逻辑像素。
- 横屏适配开启时，首次取流和手动开始播放都不再自动进入全屏，保留 PiliPlus 的视频、简介、相关内容和评论分栏；手动全屏仍可用。关闭横屏适配时维持 PiliPlus 原行为。
- 播放器半屏和全屏手势调整亮度、音量时分别按 1% 和 5% 分段触发 `selectionClick`；遵循 PiliPlus 现有“振动反馈”总开关，只在移动端手势路径工作。
- 设置导出时，正常设置区只写入 PiliPlus 可识别的主导航索引 0-2；完整本地值放入 `_piliLocalSettings`。本地重新导入会恢复完整值，纯 PiliPlus 可忽略扩展对象。无效默认页安全回退到首页。
- 补丁：`lib/pages/main/view.dart`、`lib/pages/video/view.dart`、`lib/plugin/pl_player/view/view.dart`、`lib/utils/feed_back.dart`、`lib/utils/storage.dart`、`lib/utils/storage_pref.dart`。

### 当前验证

- 已并行安装 Flutter 3.44.6 到 `D:\SDK\flutter-3.44.6`；原 `D:\SDK\flutter` 3.44.2 未被覆盖。
- `flutter pub get` 成功；`pubspec.lock` 和项目配置没有产生 Git 变更，未升级锁定依赖。
- `dart format` 已覆盖本次修改的 33 个 Dart 文件；复检为 0 个需格式化文件。
- `flutter analyze` 完成：0 个 error、0 个 warning、37 个 PiliPlus 既有 info。涉及本次触碰文件的 `network_img_layer.dart:93` 为上游原有 `errorWidget` 弃用提示。
- 首次 Debug 构建因 Kotlin 增量缓存无法跨 `C:` Pub 缓存与 `D:` 项目计算相对路径而失败；关闭 Kotlin 增量编译后，`assembleDebug` 成功。
- Debug APK：`build/app/outputs/flutter-apk/app-debug.apk`，133,771,782 字节，SHA-256 `772E01BA2B3A68F1CF6361EC801AD62C8065286E56EC0FB9C9CAA132E5EDF4B4`。
- `assembleRelease -Pkotlin.incremental=false` 成功；输出仅包含 PiliPlus 插件现有的 compileSdk、Kotlin/Gradle 迁移和弃用警告。
- Release APK：`build/app/outputs/flutter-apk/app-release.apk`，68,134,155 字节，SHA-256 `EB5C851ED1CD2E3AE20FA6F4DD4602954729EB012729B58A942333F1A55406FE`。
- `git diff --check` 通过；未发现合并冲突标记，构建产物均被 Git 忽略。
- 仓库没有 `test/` 或 `integration_test/` 测试文件，无法运行项目自动化测试套件。
- 尚待平板真机验证：六入口导航、稍后再看刷新、无缝转场进入/返回、横屏分栏不自动全屏，以及亮度/音量分段触感。

## 2026-07-14 - Seamless transition performance and main-navigation actions

- Upstream baseline: `c1aeaca09e24f67e75685c7744fd1aa0a94b439a` (PiliPlus 2.1.0). `git fetch upstream` confirmed no newer overlapping upstream implementation.
- Seamless transition remains disabled by default. The destination Hero stays black while the cover flies, heavyweight video detail subtrees are deferred, and the single snapshot is size-capped. On return, the player is replaced by that snapshot while the remaining detail page lightly scales, drops, and fades; no full-screen black scrim is used.
- Recommendation video cards explicitly register their cover as a seamless-transition source while retaining the existing emote-style card layout. Actual emote images remain excluded from transition registration.
- Main navigation now dispatches page-owned actions after the main page is settled. Favorites, Watch Later, and History refresh the active child with its existing refresh indicator when switched to; a repeat tap scrolls that active child to the top. First lazy loading is treated as the switch refresh and is not requested twice. Home, Dynamics, and Mine retain upstream behavior.
- Files: `lib/common/widgets/image/network_img_layer.dart`, `lib/common/widgets/video_card/video_card_v.dart`, `lib/pages/main/main_tab_action_controller.dart`, `lib/utils/extension/programmatic_refresh_ext.dart`, `lib/pages/main/controller.dart`, and the Favorites, Watch Later, and History views.
- Validation: targeted Flutter 3.44.6 `dart analyze` for the layered return transition has no issues. `git diff --check` passed. Final `android/gradlew.bat assembleRelease "-Pkotlin.incremental=false"` succeeded in 2m 50s. Release APK: `build/app/outputs/flutter-apk/app-release.apk`, 68,492,724 bytes, SHA-256 `56D89C7CAFA2139C24E33EC5E75693035B9F3B1FC7188D4A2DD17AD8107450F5`. Device verification remains pending.
- Local commit: `dbf0cc1a3` (`feat(local): layered return transition and tab refresh fixes`); no push or PR was created. No ADB device was connected, so recommendation and all active-subpage refresh/top behavior still require device verification.
## 2026-07-14 - Immediate active-tab scroll-to-top

- Upstream baseline: `c1aeaca09e24f67e75685c7744fd1aa0a94b439a` (PiliPlus 2.1.0). No overlapping upstream implementation was adopted.
- Re-selecting the active Favorites, Watch Later, or History main-navigation entry now starts the active child list's existing return-to-top action synchronously. It no longer waits for an unrelated list touch to produce another frame.
- Switch-in refresh remains deferred until the destination page is settled. Any intentionally queued main-tab action requests a visual update, preventing a frame callback from remaining pending when no other repaint is scheduled.
- Files: `lib/pages/main/main_tab_action_controller.dart`, `lib/pages/main/controller.dart`, `lib/pages/fav/main_tab_controller.dart`, `lib/pages/fav/view.dart`, `lib/pages/later/view.dart`, and `lib/pages/history/view.dart`.
- Validation: targeted Flutter 3.44.6 `dart analyze` reported no errors or warnings; it retained only the pre-existing `cascade_invocations` info in `lib/pages/main/controller.dart`. `git diff --check` passed. `android/gradlew.bat assembleRelease "-Pkotlin.incremental=false"` succeeded in 2m 34s. Release APK: `build/app/outputs/flutter-apk/app-release.apk`, 68,492,644 bytes, SHA-256 `C0476C6FC106BDFA0769FA63BC46EB9EF73E641E887D496C61D9967D10B745D4`. Device verification remains pending.

## 2026-07-15 - Seamless return lifecycle and tablet Favorites initialization fixes

- Upstream baseline: `c1aeaca09e24f67e75685c7744fd1aa0a94b439a` (PiliPlus 2.1.0). The fixes retain the local seamless transition and configurable main-navigation behavior; no overlapping upstream implementation is adopted.
- A route-internal pop, such as closing a persistent player BottomSheet, can be consumed by Flutter `LocalHistoryEntry` without leaving the video page. The seamless route now switches the player to the return snapshot only after `super.didPop` confirms the page will actually pop, preventing a still-active player from being left Offstage with audio continuing.
- Favorites and main-tab action controllers are now registered eagerly with `MainController`, so a Favorites page constructed from the tablet drawer or rail can always resolve its controller on first build instead of showing a Release-mode blank page.
- Files: `lib/common/widgets/seamless_video_transition.dart`, `lib/pages/main/controller.dart`.
- Validation: Flutter 3.44.6 bundled Dart 3.12.2 formatted the two Dart files with 0 changes; targeted analysis reported no errors or warnings and retained only the pre-existing `cascade_invocations` info in `lib/pages/main/controller.dart`; `git diff --check` passed; `android/gradlew.bat assembleRelease "-Pkotlin.incremental=false"` succeeded in 3m 12s. Release APK: `build/app/outputs/flutter-apk/app-release.apk`, 68,493,956 bytes, SHA-256 `2B29D59AF08D6694E21315D77695360FD30A6310956FF06EBD06EC41269607C5`. No ADB device was connected, so tablet device verification remains pending.

## 2026-07-17 - Seamless fullscreen transition for landscape adaptation

- Upstream baseline: `c1aeaca09e24f67e75685c7744fd1aa0a94b439a` (PiliPlus 2.1.0). A live `git ls-remote` check confirmed that official `main` still points to this commit; upstream has no overlapping fullscreen layout animation.
- When `horizontalScreen` is enabled, entering or exiting fullscreen now reuses the local seamless transition's 400 ms motion curve. The live player continuously expands or contracts while the intro, related-video, reply, and season panels clip, fade, scale, and shift out or back in without losing their state.
- The fullscreen controller applies the forward cubic curve in both directions: because `animateTo(0)` already reverses the value progression, this reproduces the existing Hero return's fast initial contraction and soft final settle instead of double-flipping the reverse curve.
- The transition covers wide landscape, split fallback, vertical-video three-column, and almost-square layouts for every `isFullScreen` state change. It does not depend on `seamlessVideoTransition`; disabling landscape adaptation retains the PiliPlus layout, fullscreen controller, orientation handling, and existing animations unchanged. Viewport changes during a running transition safely snap to the current fullscreen state.
- Files: `lib/common/widgets/seamless_video_transition.dart`, `lib/pages/video/view.dart`.
- Validation: Flutter 3.44.6 formatted the two Dart files; targeted `dart analyze` reported no issues; `git diff --check` passed; `android/gradlew.bat assembleRelease "-Pkotlin.incremental=false"` succeeded in 2m 15s. Release APK: `build/app/outputs/flutter-apk/app-release.apk`, 68,496,880 bytes, SHA-256 `F2C5C97737B17CD657E84EA80C8C7A99BBBB368EB170BDDE793B919277115124`. No ADB device was connected, so tablet animation and playback-continuity verification remains pending.
- Follow-up validation after the return-curve correction: formatter reported 0 changes; targeted analysis reported no issues; `git diff --check` passed; Release build succeeded in 1m 36s. APK: 68,497,308 bytes, SHA-256 `B2260A0A610124A0211BAEDCA38D9A7417ECF72984952F4C9E835E83B24D83B3`.
- No local commit, push, or PR was created.
- Performance follow-up: fullscreen state now switches the real layout once, while a temporary `SimpleVideo` layer using the same live media_kit Texture interpolates between the measured source and target rectangles. The real player remains mounted but transparent during the 400 ms flight; return reveals the target panels through a black scrim, and player controls, danmaku, and subtitles are hidden only during that flight. The shared transformation controller preserves user video scaling.
- Performance follow-up validation: formatter reported 0 changes; targeted analysis reported no issues; `git diff --check` passed; Release build succeeded in 1m 35s. APK: 68,512,736 bytes, SHA-256 `8BD62F29E2D6C17D198F1B01577C2113DCC0A87E3E8493CE89C951CFB56E1A33`. No ADB device was connected, so GPU-frame pacing and transition continuity still require device verification.
- Final validation after the portrait/PiP guard: formatter reported 0 changes; targeted analysis reported no issues; `git diff --check` passed; Release build succeeded in 1m 31s. APK: 68,513,416 bytes, SHA-256 `3D9D30B6CFA7185000ABC30C6EC66641AA168A1851CD58309F96AA9FA480207C`. No ADB device was connected, so GPU-frame pacing and transition continuity still require device verification.
- Curve restoration follow-up: the GPU overlay now transforms the raw controller value with `Cubic(0.32, 0.72, 0, 1)` before interpolating its rectangle, black return scrim, or an interrupted flight's current rectangle. This restores the local seamless transition timing in both directions and prevents linear reverse interruptions.
- Curve restoration validation: formatter reported 0 changes; targeted analysis reported no issues; sampled progress is 27.0% at 10%, 77.9% at 25%, 95.5% at 50%, and 99.2% at 75% elapsed time; `git diff --check` passed; Release build succeeded in 1m 31s. APK: 68,513,964 bytes, SHA-256 `E6A732A26C293DF48DD2486BE33883C050678A5FF071C525EC811F852FF24900`. No ADB device was connected, so final visual verification remains pending.
- Local implementation commit: c5832deff.

## 2026-08-15 - Retained landscape-fullscreen overlay fix

- Upstream baseline: `c1aeaca09e24f67e75685c7744fd1aa0a94b439a` (PiliPlus 2.1.0). The current official `main` was checked before editing and still uses the upstream direct fullscreen layout; it has no equivalent local GPU-overlay implementation or overlapping cleanup fix.
- Runtime diagnosis on a vivo PA2473 running Android 16 reproduced a five-minute stuck state in the installed APK whose SHA-256 exactly matched the repository Release artifact (`E6A732A26C293DF48DD2486BE33883C050678A5FF071C525EC811F852FF24900`). The temporary root overlay kept drawing only the shared video Texture and black scrim, while the real player host containing controls, danmaku, and subtitles stayed transparent. Input and playback remained responsive, with no crash, ANR, OOM, decoder failure, or physical display-rotation failure.
- Root cause: `PlPlayerController.isFullScreen` is shared, while pushed video routes remain mounted. A hidden earlier video route could therefore start the same root-overlay animation with its `TickerMode` disabled; its animation completion callback never ran and the overlay remained indefinitely.
- Hidden video routes now cancel their fullscreen subscription and synchronously remove any temporary overlay in `didPushNext`; `didPopNext` restores the snapped shared state and subscribes again. Only the current, visible, ticker-enabled route may create the GPU overlay.
- Every overlay exit path now converges on one idempotent cleanup routine. Animation cancellation uses `whenCompleteOrCancel`, app-background/viewport/route/dispose paths snap to the current fullscreen state, and a 700 ms hard timeout removes an overlay even if a future frame or ticker completion is lost. The existing 400 ms curve and normal landscape/fullscreen behavior are retained.
- No setting, dependency, storage format, upstream-default behavior, or non-landscape player path was changed. Files: `lib/pages/video/view.dart`, `CUSTOM_CHANGES.md`.
- Validation: Flutter 3.44.6 formatted the Dart file; targeted `dart analyze lib/pages/video/view.dart` reported no issues; `git diff --check` passed; the repository has no `test/` suite. The Android Release build succeeded in 1m 56s using the pinned Flutter SDK and a checksum-verified portable Microsoft OpenJDK 21.0.12, without changing dependencies. APK: `build/app/outputs/flutter-apk/app-release.apk`, 68,517,184 bytes, SHA-256 `1BB35C46A09EADBC6C7C6CCF9552AA01C127CBDDF40DB175288D8E4B8B4E55A5`.
- USB validation: `adb install -r` preserved app data and installed the exact APK hash on the Android 16 vivo PA2473. A four-route video stack (A-to-B-to-C-to-D) covered swipe-to-enter, button enter/exit, back-to-exit, dense danmaku, visible real controls, and returning from D to C before entering fullscreen again. Every transition restored the expected full or split layout; the retained half-screen Texture/black-overlay failure did not recur. The fresh process stayed alive with zero Flutter/FATAL/OOM/ticker/lifecycle critical-log matches. Existing caught media_kit Surface replacement warnings can still occur while switching videos and remain a separate resource follow-up.
- No local commit, push, or PR was created.
