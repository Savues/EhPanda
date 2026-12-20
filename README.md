<h1 align="center">EhPanda</h1>

<h4 align="center">An unofficial E-Hentai app for iOS</h4>

<p align="center">
<img src="https://user-images.githubusercontent.com/31207151/105609404-0acbff00-5de4-11eb-9e88-f3c6e0ba9d44.png" width="400"></img>
</p>

<p align="center">
  <a href="/README.md">English</a>・
  <a href="/READMEs/README.de.md">Deutsch</a>・
  <a href="/READMEs/README.ko.md">한국어</a>・
  <a href="/READMEs/README.jpn.md">日本語</a>・
  <a href="/READMEs/README.cht.md">繁體中文</a>・
  <a href="/READMEs/README.chs.md">简体中文</a>
</p>

<p align="center">
<b>上游 3.1.0 要求 iOS 27。本分支把门槛降到 iOS 18.0，功能一处不减。</b><br>
<i>Upstream 3.1.0 requires iOS 27. This branch runs the same app on iOS 26.</i>
</p>

## 这个分支是什么 / What this fork is

EhPanda 3.1.0 的重写版把部署目标定在 iOS 27，并且全仓不写 `#available` 守卫，
因此 iPhone / iPad 停在 iOS 26 的用户直接被挡在门外。这个分支只做一件事：
**把那层兼容性补回来**，其余代码与 3.1.0 保持一致。

| | 上游 3.1.0 | 本分支 |
|---|---|---|
| 最低系统 | iOS / iPadOS 27.0 | **iOS / iPadOS 18.0** |
| 功能 | 下载与文件夹、My Tags、Webtoon、Liquid Glass 界面 | 完全相同 |
| 构建 | Xcode 27（需要 Mac） | Xcode 27 **或** Linux（见 `Tools/linux-build`） |
| 已验证 | — | iPhone / iPad，iOS 18 与 26.4.2，LiveContainer 侧载 |

### 改了哪些 iOS 27 独占 API

全部换成「27 用系统实现，26 走回退」的形式，业务逻辑零改动：

| API | 处数 | iOS 26 回退 |
|---|---|---|
| `ToolbarOverflowMenu` | 6 | 尾部 `Menu` + `ellipsis.circle` |
| `ToolbarItem.visibilityPriority(.high)` | 2 | 不加优先级（`HighPriorityToolbarItem`） |
| `ToolbarPlacement.statusBar` | 1 | 交给系统默认 |
| `toolbarMinimizationBehavior` | 2 | 空实现 |
| `UISheetPresentationController.Placement` / `preferredPlacement` | 2 | 系统默认放置（26 无折叠屏分屏） |
| `BGTaskScheduler.submitTaskRequest` | 1 | 同步 `submit(_:)` |
| `RawSpan.load(fromByteOffset:as:_:)` 字节序重载 | 2 | `load` + `littleEndian`/`bigEndian` |
| `@Entry` 无默认值 | 3 | 补 `= nil` |

### 安装 / Install

1. 取本仓库 Releases 里的未签名 IPA。
2. 用 SideStore、AltStore 或 LiveContainer 重新签名安装。
3. 首次启动会要求确认成年，并选择匿名数据共享级别——这是 3.0 起的正常流程。

### 在 Linux 上自己打这个包

`Tools/linux-build/` 记录了完整做法：Linux 没有 `actool` 也没有 Xcode 的字符串目录符号
生成，所以脚本用官方 IPA 的 `Assets.car` 与 `.lproj` 作底版，只替换可执行文件，
并自己生成 1,147 个 `LocalizedStringResource` 符号。构建、链接、`ldid` 签名都能在
Ubuntu + Swift 6.4.3 上跑通。

### 同步策略

只做兼容层，不动业务代码，因此上游的功能修复可以直接合入。`main` 保持与
[EhPanda-Team/EhPanda](https://github.com/EhPanda-Team/EhPanda) 一致，
兼容改动集中在 `port/ios26-minimum`。

## Installation
1. Download the IPA from this fork's releases (unsigned; sign it with SideStore, AltStore or LiveContainer).
2. Install it on your device with a tool like [AltStore](https://altstore.io).

AltStore and SideStore sources in this repository (`AltStore.json`, `SideStore.json`) serve this build as well; add them once and the fork keeps updating itself.


<sub>Requires iOS / iPadOS 18.0 or later.</sub>

## Community
[![Twitter](https://img.shields.io/badge/Twitter-2CA5E0?style=for-the-badge&logo=twitter&logoColor=white)](https://twitter.com/ehpandaapp)
[![Discord](https://img.shields.io/badge/Discord-7289DA?style=for-the-badge&logo=discord&logoColor=white)](https://discord.gg/BSBE9FCBTq)
[![Telegram](https://img.shields.io/badge/Telegram-858585?style=for-the-badge&logo=telegram&logoColor=white)](https://t.me/ehpanda)

## Disclaimer
All content in this app comes from E-Hentai and is uploaded by its users.

**You access E-Hentai content at your own risk.**

## Usage Analytics and Crash Reports
EhPanda sends anonymous usage data to [TelemetryDeck](https://telemetrydeck.com) so its maintainers can see how many people use the app and which features matter. **No usage data is sent until you choose how much to share when you first open the app, and you can change your choice at any time in Settings → General → Analytics.** The [Privacy Policy](https://ehpanda.app/en/privacy/) explains exactly what each analytics level sends and what is never collected.

Released builds, the ones you download from GitHub, AltStore, SideStore or AltStore PAL, also send crash reports to [Sentry](https://sentry.io) so the maintainers can find and fix crashes. A report is sent only after the app has crashed, the next time you open it. Crash reporting sends nothing else: no usage data, no record of which screens you look at, and no performance data. Before a report leaves your device, everything about you is stripped from it (your account, cookies, gallery names and links, search text and file paths). What's left is where in the app's code the crash happened, along with your device model, iOS or iPadOS version, app version, and language and region.

Crash reporting doesn't depend on your analytics choice. It's on from the first launch at every analytics level, and there's no setting to turn it off.

Builds made from source, including forks, send neither usage data nor crash reports.
