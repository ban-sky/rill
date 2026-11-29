# 溪音 Rill Beta

只连接音乐媒体服务器的 Windows / Android 播放器。连接 Navidrome、Airsonic 或兼容 Subsonic API 的服务器，浏览歌曲、专辑、艺人和歌单，边听边缓存，并跟随滚动歌词。

> 当前：`1.0.0 Beta` · Flutter 3.50.1 · MIT License

## 测试版规则

- 从 `1.0.0` 重新开始测试版版本号。
- 正式版发布前，每次更新只递增最小版本：`1.0.0 → 1.0.1 → 1.0.2`。
- 发布 `1.0.0` 时自动删除此前的 `v1.0.0`、`v1.1.0`、`v1.2.0`、`v1.2.1` Release 与 Tag。
- 之后的测试版继续以 `[release]` 提交信息触发构建；正式版另行切换到 `1.0.0` 正式命名。

从旧的 `1.2.x` 测试版切换时，内置更新不会降级到 `1.0.0 Beta`，请手动下载安装。Android 覆盖安装依赖同一签名；若提示签名冲突，先卸载旧版。

## 功能

- **发现**：每日推荐、最近添加的专辑与歌曲、歌单、艺人。
- **资料库**：歌曲、专辑、艺人三个标签页，支持播放全部、随机、收藏。
- **歌单**：读取服务器歌单，新建、重命名、删除、增删歌曲。
- **搜索**：搜索歌曲、专辑和艺人，可直接播放或加入队列。
- **收藏**：歌曲、专辑、艺人收藏与服务器同步。
- **播放**：media_kit；进度、上一首/下一首、随机、循环、音量、可排序队列。
- **歌词**：全屏滚动歌词，逐行高亮居中，支持翻译行，点击跳转；来源为 LRCLIB、网易云音乐、lyrics.ovh。
- **边听边存**：播放时后台缓存音频，已缓存歌曲优先本地播放；可设置 512 MB–8 GB 上限，LRU 清理，支持单曲删除和清空。
- **多服务器**：保存并切换多个服务器，密码仅在本地生成 Subsonic 令牌。
- **软件内更新**：从 GitHub Releases 检查测试版；Windows 下载安装包，Android 下载 APK 并调起安装器。
- **界面**：默认浅色，桌面侧栏 + 底部播放条；移动端五标签 + 悬浮迷你播放器。

## 平台

- Windows 10/11 x64：安装包或便携版。
- Android 7.0+（`minSdk 24`）：APK。

## Android 签名

GitHub Actions 使用缓存的调试签名密钥 `rill-android-debug-keystore-v1` 重新签名 APK，并显式启用 **v1 + v2 + v3** 签名方案。这样后续测试版可以覆盖安装；首次从旧版切换或缓存被清除时，可能仍需卸载重装。

发布前会执行 `apksigner verify`，确认三种方案均为 `true`。仓库不包含签名密钥。

## 连接服务器

1. 打开 App，选择「连接媒体服务器」。
2. 填写地址，例如 `http://192.168.1.10:4533` 或 `https://music.example.com`。
3. 填写用户名和密码；只用于生成 `md5(password + salt)` 令牌。
4. 保存后先 `ping`，再加载曲库。

Android 已允许局域网明文 HTTP；公网建议 HTTPS。

## 构建

```bash
flutter pub get
flutter analyze
flutter test
flutter build windows --release
flutter build apk --release
```

Windows 安装包：

```bash
iscc /DMyAppVersion=1.0.0 /DMyAppBuild=1 installer/rill.iss
```

安装向导仅含简体中文（`installer/ChineseSimplified.isl`）。

## 发布

`.github/workflows/build.yml` 在 push `main` 或 tag `v*` 时运行；提交信息包含 `[release]` 会发布当前 `pubspec.yaml` 版本。发布步骤会上传：

- `Rill-<version>-windows-x64-setup.exe`
- `Rill-<version>-windows-x64-portable.zip`
- `Rill-<version>-android.apk`

## 数据与隐私

- 曲库与播放进度只与你的服务器通信。
- 歌词请求只发送当前歌曲的标题、艺人、专辑和时长。
- 缓存位于应用私有目录，不上传。
- 更新请求只访问 GitHub Releases。

## 限制

- 仅支持 Subsonic 兼容服务器；不支持 Emby/Jellyfin/Plex。
- 歌词来自第三方免费接口，可能限流。
- Windows 安装包未做代码签名，SmartScreen 可能提示未知发布者。
