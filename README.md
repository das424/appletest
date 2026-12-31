# Apple Music Lite

这个仓库采用 Windows 本地编写、GitHub macOS runner 编译、Sideloadly 安装的流程。

## 当前验证包

`ValidationApp` 只显示编译成功提示，用来验证 GitHub Actions 是否能完成 Xcode 编译、IPA 打包和 artifact 下载。

工作流文件位于 `.github/workflows/build-validation.yml`。它会在 macOS runner 上执行 `xcodebuild`，生成未签名的 `BuildCheck-unsigned.ipa`。

## 验证步骤

1. 在 GitHub 新建一个仓库。
2. 将本目录中的文件提交并推送到仓库。
3. 打开仓库的 Actions 页面，选择 `Build validation IPA`。
4. 点击 `Run workflow`，等待任务完成。
5. 从任务底部的 artifact 下载 `build-check-ipa`。
6. 解压得到 `BuildCheck-unsigned.ipa`，拖入 Sideloadly。
7. 在 Sideloadly 中选择已经识别的 iPhone，填写 Apple ID 并开始安装。

验证包不包含 Apple Music 功能，也不需要 MusicKit 权限。安装成功后，说明 Windows 本地编写、GitHub macOS 编译和 Sideloadly 安装这条链路可用。

## 自动刷新

Sideloadly 的后台服务需要保持运行，iPhone 需要通过 USB 或 Wi-Fi 配对并被识别。普通 Apple ID 的签名通常只有约 7 天，后台服务会在到期前尝试重新签名和安装。

## 重要限制

这个仓库目前只包含验证包。验证通过后再加入 Apple Music、NAS、下载和资料库排序功能。Apple Music 的 MusicKit capability 需要在 Xcode 的 App ID 和签名配置中启用，普通免费 Apple ID 可能无法使用全部 MusicKit 权限。
