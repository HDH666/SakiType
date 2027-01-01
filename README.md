# Hex Cloud

面向 Apple silicon Mac 的中文云听写工具。基于 Hex 的 Blood 分支，使用云端语音识别。没有本地模型或离线识别。识别服务协议和听写会话使用 Blood 实现。

## 下载安装

[下载 Hex Cloud 0.1.3（DMG）](https://github.com/HDH666/Hex-Cloud/releases/download/v0.1.3/Hex-Cloud-0.1.3-arm64.dmg) · [发布说明和 SHA-256 校验文件](https://github.com/HDH666/Hex-Cloud/releases/tag/v0.1.3)

在菜单栏打开设置，应用名旁会显示版本号与构建号。本版为 **v0.1.3 · 构建 18**。

在「设置 → 输出」中关闭「流式字幕」，就能切换到随声音变化的像素点阵。默认开启字幕，两种模式都在松开快捷键后输入最终文字。

需要 Apple 芯片 Mac 和 macOS 15 或更高版本。升级前先从菜单栏退出旧版。打开 DMG，将 Hex Cloud 拖入 Applications，再从“应用程序”启动。安装包已包含运行所需的库，无需安装开发工具。

已发布的 0.1.3 使用临时签名。此后的主分支及版本标签构建使用固定的 CI 自签名证书，未经 Apple 公证。macOS 可能拦截首次启动，升级后也可能需要重新授权麦克风和辅助功能。请先核对下载来源与校验值，确认信任后再参考 [Apple 的打开说明](https://support.apple.com/zh-cn/102445)。无需关闭系统安全保护。

## 使用

首次启动会申请麦克风和辅助功能权限。仅在监听器缺少按键事件时提示开启输入监控，点击设置中的按钮才申请。系统提示需本人确认。没有云端识别配置时，在菜单栏设置中启用或导入一次。看到“快捷键监听中”后，在目标输入框按住左 Option 说话，松开上屏，Esc 取消。尾音收集时再按可接着说，已提交后请等文字出来再开始下一句。可切换成按一次开始、再按一次结束。识别失败时可从菜单重试或丢弃。润色失败时可从菜单复制已有草稿。

- 音频发送给第三方云端服务。关闭常开时，听写结束即释放设备。开启常开时，听写会带上按键前最多 240 毫秒的声音，空闲时不上传。
- 服务凭据保存在 `~/Library/Application Support/Hex Cloud/voice-buddy.json`。该文件为明文，权限 600，请勿分享或提交。失败音频仅在内存暂存，最多 10 分钟。单次录音达到约 250 秒会结束并请求识别。
- 默认本机保留最近 100 条文字，可关闭后续保存。已保存的记录可单条删除。
- 这是社区客户端，未验证长期服务可用性。当前目标为 macOS 15 及以上。

下载 DMG 和 SHA256SUMS.txt 后，在下载目录执行 `shasum -a 256 -c SHA256SUMS.txt`，应显示安装包文件名和 OK。

## 开发

[构建记录](https://github.com/HDH666/Hex-Cloud/actions/workflows/release.yml) · [0.1.3 更新说明](docs/releases/0.1.3.md)

公开仓库从 0.1.0 的源码快照开始。开发记录中的早期本地提交号、分支和回退包仅用于追溯原开发环境。

构建需要 Xcode 命令行工具、Blood 0.0.29 和 OpenSSL 3。支持自定义依赖路径，详见 [Blood 迁移记录](docs/cloud/BLOOD.md)。无需 Rust、Cargo 或 Go。

先读 [开发规范](AGENTS.md) 和 [开发手册](docs/cloud/DEVELOPMENT.md)。需求、里程碑、验收证据分别见 [PRD](docs/cloud/PRD.md)、[计划](PLAN.md)、[验收表](docs/cloud/QA.md)。[上游跟踪](UPSTREAM.md)记录云端识别模块、Blood Hex 和 Blood 的版本差异。

```sh
brew install openssl@3
bash scripts/install-toolchain.sh
bash scripts/bootstrap.sh
bash scripts/test.sh
bash scripts/build.sh
```

个人自用无需开发者证书。单独构建运行 `bash scripts/build.sh`，启动运行 `open ".build/Hex Cloud.app"`。已配置[本地签名身份](docs/cloud/DEVELOPMENT.md)时，构建自动复用同一张证书。首次配置或更换身份时，系统可能要求重新授权。构建脚本不会安装应用、修改原 Hex 或向云端服务注册。
