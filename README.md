# 溪音 Rill

一款安静、简约的本地音乐流媒体播放器，面向 **Windows** 与 **Android**。它把本机音乐整理成曲库，提供同步歌词、在线发现和局域网 Subsonic 串流，界面采用低饱和的暖纸色与苔绿色。

> 当前版本：`1.1.0` · Flutter 3.50.1 · MIT License

## 功能

- **本地曲库**：递归扫描音乐文件夹，读取标题、艺人、专辑、封面、时长、码率等标签；相同文件按修改时间与大小复用缓存。
- **播放**：基于 `media_kit`，支持播放/暂停、上一首/下一首、进度拖动、音量与静音、随机播放、列表循环/单曲循环、播放队列排序与移除。
- **同步歌词**：内嵌歌词与同名 `.lrc` 优先，随后依次尝试 LRCLIB、网易云音乐、lyrics.ovh；支持翻译行合并、逐行高亮、点击歌词跳转。
- **在线发现**：Audius、iTunes Search（30 秒试听）、Internet Archive、Jamendo（需自行配置免费 Client ID）。只接入公开、允许试听或公共领域的内容。
- **局域网串流**：内置 Subsonic 兼容服务，默认端口 `4533`，可在设置中查看地址与二维码，供 Symfonium、Feishin、Subtracks 等客户端使用。
- **连接 Navidrome**：在「服务器」页添加 Navidrome、Airsonic、Subsonic 等兼容服务，浏览远程专辑、搜索歌曲并直接串流；支持 HTTP 局域网地址与令牌认证。
- **软件内更新**：从 GitHub Releases 检查新版本，Windows 下载新的安装程序，Android 下载 APK 并调起系统安装器。
- **响应式界面**：桌面端侧栏 + 内容区，移动端底部导航 + 迷你播放器；完整播放页在宽屏并列展示封面与歌词。
- **明暗主题**：暖纸色 / 深墨色两套配色，跟随系统或手动切换。

## 截图

构建完成后可在 `docs/screenshots/` 放置截图。当前仓库未包含运行时截图。

## 下载与安装

发布产物由 GitHub Actions 生成，统一发布在 [Releases](https://github.com/ban-sky/rill/releases/latest)：

- Windows：`Rill-<version>-windows-x64-setup.exe`（Inno Setup 安装包，简体中文向导）
- Windows 便携版：`Rill-<version>-windows-x64-portable.zip`（解压后运行 `rill.exe`）
- Android：`Rill-<version>-android.apk`

若没有配置 Android 签名密钥，CI 产出的 APK 使用 debug 签名，适合自用测试，不适合上架应用商店。

Windows 10/11 通常已自带运行库；如果启动时提示缺少 `VCRUNTIME140_1.dll` 或 `MSVCP140.dll`，请安装 [Microsoft Visual C++ 2015–2022 Redistributable (x64)](https://aka.ms/vs/17/release/vc_redist.x64.exe)。安装包未做代码签名，首次运行可能出现 SmartScreen 提示，选择“更多信息 → 仍要运行”即可。

## 从源码构建

### 环境

- Flutter `3.50.1`（stable，Dart 3.14）
- Windows：Visual Studio 2022（Desktop development with C++）、Inno Setup 6（仅打包安装包）
- Android：JDK 17、Android SDK Platform 36

```bash
flutter pub get
flutter analyze
flutter test

# Windows
flutter build windows --release

# Android
flutter build apk --release
```

Windows 安装包：

```powershell
& "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" installer\rill.iss
```

输出在 `installer/Output/`。安装向导使用随仓库附带的 `installer/ChineseSimplified.isl`，不需要额外安装中文语言包。

### 应用图标

图标由纯 Node 脚本生成（不依赖第三方包）：

```bash
node tool/make_icon.js
dart run flutter_launcher_icons
```

## GitHub Actions

工作流：`.github/workflows/build.yml`

- 推送到 `main`：运行 analyze/test，并构建 Windows 安装包、便携版与 Android APK。
- 推送 `v*` 标签：额外创建 GitHub Release 并上传产物。
- 手动触发：Actions → build → Run workflow。

### Android 发布签名（可选）

在仓库 Secrets 中添加：

| Secret | 说明 |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | `.jks` 文件的 Base64 |
| `ANDROID_KEYSTORE_PASSWORD` | keystore 密码 |
| `ANDROID_KEY_ALIAS` | key alias |
| `ANDROID_KEY_PASSWORD` | key 密码 |

CI 会生成 `android/key.properties`。本地构建时可自行创建该文件（已被 `.gitignore` 忽略），格式：

```properties
storeFile=/absolute/path/to/rill-release.jks
storePassword=...
keyAlias=...
keyPassword=...
```

## 数据与隐私

- 曲库索引与封面缓存在应用支持目录：
  - Windows：`%APPDATA%\com.rill\rill`
  - Android：应用私有目录 `files/`
- 设置、收藏、服务端口与密码保存在本机 `SharedPreferences`。
- 歌词和在线搜索会把你输入的歌曲信息发送到对应公共服务；不会上传本地音频文件。
- 内置 Subsonic 服务仅在局域网监听，请使用设置页生成的高强度密码，不要在公网直接暴露端口。

## 连接外部媒体服务器（v1.1）

在「服务器」页填写 Navidrome / Airsonic / Subsonic 的根地址、用户名和密码即可连接。客户端使用 Subsonic JSON API 与令牌认证（不发送明文密码），支持浏览最新专辑、专辑详情、搜索和流式播放。

> 目前只支持 HTTP(S) 服务器地址。Android 已允许局域网明文 HTTP；如果服务在公网，建议使用 HTTPS。

## Subsonic 兼容性

服务实现了常用只读与收藏接口，包括 `ping`、`getMusicFolders`、`getIndexes`、`getArtists`、`getArtist`、`getAlbum`、`getSong`、`getAlbumList2`、`getRandomSongs`、`search3`、`getStarred2`、`star`/`unstar`、`scrobble`、`getLyrics`、`getLyricsBySongId`、`stream`、`download`、`getCoverArt`、`getMusicDirectory`、`getScanStatus`、`startScan`。播放列表、电台、播客等接口返回空占位。

示例：

```bash
curl "http://127.0.0.1:4533/rest/ping.view?u=rill&p=你的密码&v=1.16.1&c=Rill&f=json"
```

## 歌词提供方

| 提供方 | 接口 | 说明 |
| --- | --- | --- |
| 本地 | 同名 `.lrc` / 音频标签 | 不联网，优先级最高 |
| LRCLIB | `https://lrclib.net/api/get`、`/api/search` | 免费、无需 Key |
| 网易云音乐 | `https://music.163.com/api/search/get`、`/api/song/lyric` | 公共接口，可能限流 |
| lyrics.ovh | `https://api.lyrics.ovh/v1/{artist}/{title}` | 多为纯文本歌词 |

可在设置中逐项关闭。接口属于第三方公共服务，稳定性与可用性不受本项目控制。

## 在线音乐来源

| 来源 | 内容 | 授权/说明 |
| --- | --- | --- |
| Audius | 完整曲目 | 艺人自主上传的公开内容 |
| iTunes Search | 30 秒试听 | Apple 提供的预览片段 |
| Internet Archive | 公共领域录音 | 以条目实际授权为准 |
| Jamendo | CC 授权完整曲目 | 需免费 Client ID |

本项目不抓取、不解析、不提供任何盗版或付费音乐资源。请仅播放你拥有版权或获得授权的内容，并遵守各服务条款。

## 已知限制

- Android 暂未接入 `audio_service` 后台播放通知与锁屏控制；长时间后台播放可能被系统回收。
- 自动更新未做代码签名校验；Windows 安装包未签名，SmartScreen 仍可能提示。Android 首次安装需要允许「安装未知应用」。
- 从 1.0.0 升级到 1.1.0 时，早期 CI 使用的 Android 调试签名已变化，系统可能提示“应用未安装”。遇到时请卸载旧版后安装 1.1.0（会清除本机设置）。1.1.0 起 CI 会缓存同一个调试签名，之后的版本可直接覆盖安装。
- 内置服务不做音频转码，客户端需支持源文件格式。
- 不包含 iOS/macOS/Linux 发布配置。
- 首次扫描大曲库需要时间，扫描过程可取消。

## 开发结构

```
lib/
  core/          主题、格式化、LRC 解析、平台工具
  data/          模型、扫描器、缓存、歌词与在线音乐服务
  data/remote/   Navidrome / Subsonic 客户端
  data/services/ 歌词、在线音乐、更新检查
  server/        Subsonic 服务与适配层
  state/         设置、曲库、播放器、远程曲库控制器
  features/      首页、曲库、服务器、专辑/艺人、在线、播放器、设置、外壳
test/            纯 Dart 单元测试
installer/       Inno Setup 脚本
tool/            图标生成脚本
.github/         CI/Release 工作流
```

## License

MIT。第三方 API、商标与音频内容归各自权利人所有。
