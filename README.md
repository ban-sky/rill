# 溪音 Rill

一款只连接音乐媒体服务器的安静播放器，面向 **Windows** 与 **Android**。连接 Navidrome、Airsonic 或任意兼容 Subsonic API 的服务器后，在深色沉浸界面里浏览曲库、整理歌单、收藏歌曲，并跟着歌词听完一首歌。

> 当前版本：`1.2.0` · Flutter 3.50.1 · MIT License

## 这是什么

溪音 Rill 是一个 **Subsonic 客户端**，不扫描本机文件，也不提供在线音乐搜索。音乐始终存放在你自己的服务器上，App 只负责浏览、串流与播放。

支持的服务器：

- Navidrome（推荐）
- Airsonic / Airsonic-Advanced
- 其他兼容 Subsonic API 1.16.1 的媒体服务器

## 功能

- **发现**：每日推荐、最近添加的专辑与歌曲、歌单和艺人入口。
- **资料库**：歌曲 / 专辑 / 艺人三个标签页；支持播放全部、随机播放、收藏。
- **歌单**：读取服务器歌单，新建、重命名、删除，添加或移除歌曲。
- **搜索**：一次搜索专辑、艺人与歌曲，结果可直接播放或加入队列。
- **收藏**：歌曲、专辑、艺人收藏与服务器同步。
- **播放**：基于 `media_kit`，支持进度拖动、上一首/下一首、随机、列表循环/单曲循环、音量与静音、可排序播放队列。
- **沉浸播放页**：封面取色模糊背景、大封面、底部工具区；移动端可一键切换到全屏歌词。
- **滚动歌词**：逐行高亮并自动居中，点击任意歌词跳转；支持翻译行。歌词依次尝试 LRCLIB、网易云音乐、lyrics.ovh。
- **多服务器**：保存多个服务器并在侧栏/设置中切换；密码仅用于本地生成 Subsonic 令牌。
- **软件内更新**：从 GitHub Releases 检查版本；Windows 下载安装包，Android 下载 APK 并调起系统安装器。
- **明暗主题**：默认深色，可切换浅色或跟随系统；桌面侧栏与移动底栏自适应。

## 下载与安装

发布产物由 GitHub Actions 生成，统一放在 [Releases](https://github.com/ban-sky/rill/releases/latest)：

- Windows 安装包：`Rill-<version>-windows-x64-setup.exe`（Inno Setup，简体中文向导）
- Windows 便携版：`Rill-<version>-windows-x64-portable.zip`（解压后运行 `rill.exe`）
- Android：`Rill-<version>-android.apk`

要求：Windows 10/11 x64；Android 7.0 及以上（`minSdk 24`）。安装包目前未做代码签名，Windows SmartScreen 可能提示“未知发布者”，请核对下载来源后选择“仍要运行”。

### 首次连接

1. 打开 App，点击「连接服务器」。
2. 填写服务器地址，例如 `http://192.168.1.10:4533` 或 `https://music.example.com`。
3. 填写服务器用户名和密码；App 会用 `md5(password + salt)` 生成令牌，不把明文密码放进请求 URL。
4. 保存后会先 `ping` 验证，再加载曲库。

局域网 HTTP 地址可以直连（Android 已允许明文流量）；公网建议使用 HTTPS。

## 歌词与网络

歌词只在你打开播放页时按需请求，不上传曲库信息。默认依次尝试：

1. [LRCLIB](https://lrclib.net)
2. 网易云音乐公开接口
3. [lyrics.ovh](https://lyrics.ovh)

可在「设置 → 歌词」中关闭任意来源。歌词接口均为第三方免费服务，可能限流或不可用，App 会继续尝试下一个来源。

## 从源码构建

需要 Flutter 3.50.1（Dart 3.14）。项目使用 `material_ui` 包，Material 3 类名为 `*ThemeData`，颜色透明度使用 `.withValues(alpha:)`。

```bash
flutter pub get
flutter analyze
flutter test
flutter build windows --release
flutter build apk --release
```

Windows 安装包使用 Inno Setup 6：

```bash
iscc /DMyAppVersion=1.2.0 /DMyAppBuild=3 installer/rill.iss
```

安装脚本只包含简体中文（`installer/ChineseSimplified.isl`），输出到 `installer/Output/`。

## GitHub Actions

`.github/workflows/build.yml` 包含四个任务：

- `test`：`flutter pub get`、`flutter analyze`、`flutter test`
- `windows`：构建 Windows Release，生成安装包与便携 zip
- `android`：构建 release APK（可用 Secrets 覆盖签名）
- `release`：标签 `v*` 或提交信息包含 `[release]` 时，发布安装包、便携包与 APK

Android release 默认使用 CI 缓存的调试签名（`rill-android-debug-keystore-v1`），便于连续版本覆盖安装；这不是上架商店的正式签名。若系统提示签名不一致，请先卸载旧版再安装（会清除本机设置）。正式分发请配置 `ANDROID_KEYSTORE_BASE64`、`ANDROID_KEYSTORE_PASSWORD`、`ANDROID_KEY_ALIAS`、`ANDROID_KEY_PASSWORD` 四个 Secrets。

## 安全与隐私

- 服务器地址、用户名、密码保存在本机 `SharedPreferences` 中，未额外加密；请为服务器使用独立密码。
- Subsonic 请求使用令牌认证；串流与封面 URL 仍包含该令牌，请勿随意分享。
- 歌词查询会把曲名、艺人、专辑和时长发送给歌词服务；不需要时可在设置中关闭。
- 更新检查访问 `api.github.com`，只读取公开 Release 信息。

## 已知限制

- 不扫描本地文件，不支持离线下载；没有媒体服务器时只能停留在连接页。
- 不支持 Emby / Jellyfin / Plex 的原生 API（它们若提供 Subsonic 兼容层则可尝试）。
- 没有 iOS、Linux 或 macOS 发布包。
- 歌词滚动与播放器交互尚未在真实 Windows/Android 设备上做完整手工测试。

## 目录

```
lib/
  core/            主题、格式化、LRC 解析
  data/
    models/        Track / Lyrics
    remote/        Subsonic 客户端、远程模型
    services/      歌词、更新检查
  state/           设置、远程曲库、播放器
  features/
    discover/      发现
    library/       资料库、专辑、艺人、收藏
    playlists/     歌单、添加到歌单
    search/        搜索
    servers/       服务器连接与管理
    settings/      设置
    player/        播放页、迷你播放器、队列
    shell/         桌面侧栏 / 移动导航
```

## License

MIT
