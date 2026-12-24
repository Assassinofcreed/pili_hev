# pili_hev · A custom build of PiliPlus

[中文](README.md) · English

This fork of [PiliPlus 2.2.1](https://github.com/bggRGjQaUbCoE/PiliPlus/commit/217fb54f51f6764176319bbdedab2a7522d75401) is a third-party Bilibili client focused on Android phones and tablets.

## Changes in this fork

- **Interface and navigation** — Liquid Glass effects, customizable home tabs and shortcuts.
- **Playback** — A smooth transition from the video thumbnail to the player, with fixes for landscape playback and scroll position when returning to the feed.
- **Danmaku** — Masking helps keep the subject visible, and similar comments can be merged.
- **Mobile SponsorBlock** — Choose how to skip segments by category and configure a service mirror.

## Build for Android

Set up Flutter, the Android SDK and signing credentials. Run the following command in PowerShell from the repository root.

```powershell
.\tool\build_liquid_android.ps1
```

The [build script](tool/build_liquid_android.ps1) enables Liquid Glass and verifies the signature. [Upstream releases](https://github.com/bggRGjQaUbCoE/PiliPlus/releases) contain the original app without these customizations.

## Credits

Thanks to [PiliPlus](https://github.com/bggRGjQaUbCoE/PiliPlus) and its contributors. This fork retains the [GPL-3.0 license](LICENSE). The upstream disclaimer and acknowledgements follow.

## Disclaimer

PiliPlus is a personal project developed for educational purposes, intended only for learning and testing. Please delete it within 24 hours of downloading.
All APIs used were collected from the official website. This project does not provide any cracked content.

Credit to the original project: [guozhigq/pilipala](https://github.com/guozhigq/pilipala).
Credit to the upstream project: [orz12/PiliPalaX](https://github.com/orz12/PiliPalaX).
This repository makes more extensive changes. Thank you to the original authors for sharing their work as open source.

Thank you for using PiliPlus.

## Acknowledgements

- [bilibili-API-collect](https://github.com/SocialSisterYi/bilibili-API-collect)
- [flutter_meedu_videoplayer](https://github.com/zezo357/flutter_meedu_videoplayer)
- [media-kit](https://github.com/media-kit/media-kit)
- [dio](https://pub.dev/packages/dio)
- And others
