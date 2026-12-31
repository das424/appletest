# Apple Music Lite

这是一个 SwiftUI iPhone 应用，使用 Windows 本地编辑、GitHub Actions 的 macOS runner 编译，再用 Sideloadly 安装到已连接的 iPhone。

## 当前功能

- 使用当前设备的 Apple Music 账号读取资料库
- 使用 MusicKit 搜索 Apple Music 曲目
- 资料库随机打乱
- 调用 Apple Music 系统播放器播放曲目
- 添加 NAS 的 HTTP 或 HTTPS JSON 清单
- 支持 NAS 基本认证
- 下载 NAS 音频到应用的本地目录并播放
- 通过 Apple Music API 重置“我喜欢”曲目

Apple Music 曲目受系统 DRM 保护，应用不能把它导出为普通音频文件。NAS 音频可以下载。

## NAS 清单

在 NAS 地址下放置 `apple-music.json`，例如：

```json
{
  "tracks": [
    {
      "id": "1",
      "title": "Song name",
      "artist": "Artist name",
      "album": "Album name",
      "file": "music/song.m4a",
      "artwork": "art/song.jpg",
      "duration": 210
    }
  ]
}
```

`file` 和 `artwork` 支持相对地址，也支持完整 URL。NAS 账号密码保存到 iPhone 钥匙串。

## GitHub Actions

工作流文件位于 `.github/workflows/build-validation.yml`。在 Actions 页面运行 `Build AppleMusicLite IPA`，完成后下载 `applemusiclite-ipa` artifact，解压得到 `AppleMusicLite-unsigned.ipa`，再拖入 Sideloadly。

当前工作流使用 `macos-15-intel`，因为仓库已经不再提供旧的 `macos-13` 标签。

## 签名和自动刷新

这个工程产出的是未签名 IPA。Sideloadly 在本机使用你的 Apple ID 重新签名并安装。普通免费 Apple ID 的签名通常约 7 天有效，Sideloadly 的 Wi-Fi 刷新服务需要保持运行，并且 iPhone 需要保持配对和可见。

MusicKit 需要在 Apple Developer 的 App ID 中启用对应 capability。未配置 capability 时，应用仍然可以编译，但资料库和搜索授权可能在设备上失败。
