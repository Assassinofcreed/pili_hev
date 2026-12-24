# pili_hev · PiliPlus 定制版

中文 · [English](README.en.md)

这是基于 [PiliPlus 2.2.1](https://github.com/bggRGjQaUbCoE/PiliPlus/commit/217fb54f51f6764176319bbdedab2a7522d75401) 的哔哩哔哩第三方客户端，主要改进 Android 手机和平板上的浏览与播放体验。

## 这个版本改了什么

- **界面与导航**　加入液态玻璃效果，支持自定义主页标签和快捷入口。
- **视频转场**　从列表进入播放页时，封面平滑过渡到播放器。调整了横屏播放、退出全屏和返回列表时的显示与滚动位置。
- **弹幕**　支持遮罩和相似弹幕合并，减少弹幕对画面主体的遮挡。
- **空降助手**　可按片段类别设置跳过行为，也可以配置服务镜像。

## 构建 Android 版

准备好 Flutter、Android SDK 和签名配置后，在仓库根目录用 PowerShell 运行以下命令。

```powershell
.\tool\build_liquid_android.ps1
```

[构建脚本](tool/build_liquid_android.ps1) 会启用液态玻璃并校验签名。[上游发布页](https://github.com/bggRGjQaUbCoE/PiliPlus/releases) 提供的是原版安装包，不包含本仓库的定制功能。

## 项目来源

感谢 [PiliPlus](https://github.com/bggRGjQaUbCoE/PiliPlus) 及其贡献者。项目沿用 [GPL-3.0 许可证](LICENSE)。以下保留上游声明和致谢。

## 声明

此项目（PiliPlus）是个人为了兴趣而开发，仅用于学习和测试，请于下载后24小时内删除。
所用API皆从官方网站收集，不提供任何破解内容。
在此致敬原作者：[guozhigq/pilipala](https://github.com/guozhigq/pilipala)
在此致敬上游作者：[orz12/PiliPalaX](https://github.com/orz12/PiliPalaX)
本仓库做了更激进的修改，感谢原作者的开源精神。

感谢使用


<br/>

## 致谢

- [bilibili-API-collect](https://github.com/SocialSisterYi/bilibili-API-collect)
- [flutter_meedu_videoplayer](https://github.com/zezo357/flutter_meedu_videoplayer)
- [media-kit](https://github.com/media-kit/media-kit)
- [dio](https://pub.dev/packages/dio)
- 等等
