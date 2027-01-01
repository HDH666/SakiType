<p align="center">
  <img src="docs/SakiType.png" width="160" alt="祥子一手扶着耳麦，一手拿蓝色钢笔在本子上记笔记">
</p>

<h1 align="center">SakiType</h1>

<p align="center">
  你只管说，祥子来写。<br>
  <a href="https://github.com/HDH666/SakiType/releases/download/v0.1.2/SakiType-0.1.2-arm64.dmg">下载 SakiType 0.1.2（Apple 芯片）</a> · <a href="https://github.com/HDH666/SakiType/releases/tag/v0.1.2">发布说明与校验文件</a>
</p>

**SakiType 是一款开源的 macOS 菜单栏语音听写工具。** 把光标放进聊天框、文档或编辑器，按住左边的 **Option** 说话，松开后，识别好的文字就会写到光标处。

### 🎧 关于「一辈子」的售后咨询

「祥子，你愿意一辈子帮我打字吗？」

「当然。请按住左边的 **Option** 说话。」

「……要按一辈子吗？」

「您可以在设置里改成 **按一次开始，再按一次结束**。」

左手大拇指松了一口气。

### 耳麦里听，笔记本上写

说话时，浮窗默认显示一小团跟着声音跳动的蓝白像素点，菜单栏里的声波气泡保持单色。

想边说边看文字？在「设置 → 输出」里打开「流式字幕」。字幕是草稿，识别过程中还会改。两种模式都会等你松开按键、结果确定后，再把文字一次写进输入框。

有背景音乐时，听写期间默认保留原音量的 20%，结束后恢复。在「设置 → 通用」里可调整到 0–100%，设为 100% 就不会降低音量。

「设置 → 输出」底部可以粘贴正则规则，实时预览听写结果。按回车或离开输入框保存，清空即可关闭。

写长文时，可以把快捷键改成按一次开始、再按一次结束。想找昨天说过的那句话，打开「历史记录」搜几个字，点一下就能复制。

### 第一次接通

需要 Apple 芯片 Mac 和 macOS 15 或更高版本。打开 DMG，把应用拖进「应用程序」，从那里启动。

从 0.1 或 0.1.1 升级时，请先退出旧版，再将新版拖进「应用程序」替换。**0.1.2 构建 39** 沿用原有配置、快捷键和历史记录。以后可以直接在菜单栏检查更新。

按提示授予麦克风和辅助功能权限，再从菜单栏打开设置，启用或导入云端识别配置。看到「快捷键监听中」，就可以打开备忘录试一句了。

**听写需要联网。** 音频会发给第三方云端服务识别。文字历史默认在这台 Mac 上保留最近 100 条，可以关闭后续保存。识别失败时，供重试的录音只在内存中暂存，最长 10 分钟。

<details>
<summary>录音、隐私和升级说明</summary>

- 按 Esc 取消。识别失败时可以从菜单栏重试或丢弃录音。单次听写最长约 250 秒。
- 默认在听写结束后释放麦克风。开启常开麦克风后，会带上按键前最多 240 毫秒的声音，空闲时不上传。
- 云端凭据保存在本机明文文件 `~/Library/Application Support/SakiType/voice-buddy.json`，权限为 600。请勿分享或提交这个文件。
- 仅在快捷键监听异常时，应用才可能提示开启输入监控。切换签名身份后，macOS 可能要求重新授权。
- 从 0.1.2 开始，每天自动检查一次 GitHub 正式版，也可以从菜单栏点「检查更新…」。发现新版后，点「更新并重启」即可下载、校验并安装。请将 SakiType 放在「应用程序」文件夹。旧版需要先手动升级一次。
- 将 DMG 和 SHA256SUMS.txt 下载到同一目录，运行 `shasum -a 256 -c SHA256SUMS.txt` 核对安装包。

</details>

### 幕后分工 · 项目结构

祥子手边只有一副耳麦和一本笔记。按键、收音、识别和落笔这几件事，分别放在这里。

```text
├── cmd/sakitype/            串起一次听写，从按下快捷键到写入文字
├── src/
│   ├── dictation/           处理按键、尾音和取消
│   └── hud/                 绘制浮窗、实时字幕和随声音跳动的点阵
├── libs/
│   ├── cloud_asr/           用 Blood 实现云端识别协议和会话
│   ├── dsp/                 处理音频采样和音量
│   └── host/mac/            接入麦克风、菜单栏、设置和剪贴板
└── scripts/                 构建、测试、签名和制作 DMG
```

### 在自己的 Mac 上跑起来

装好 Xcode 命令行工具和 Homebrew，在项目根目录运行以下命令。脚本会准备 Blood 0.0.29 和项目依赖。

```sh
brew install openssl@3
bash scripts/install-toolchain.sh
bash scripts/bootstrap.sh
bash scripts/test.sh
bash scripts/build.sh
open ".build/SakiType.app"
```

日常重新构建只需运行 `bash scripts/build.sh`。已有本地签名配置时，脚本会复用同一张证书。

[开发手册](docs/cloud/DEVELOPMENT.md) · [开发约定](AGENTS.md) · [产品需求](docs/cloud/PRD.md) · [里程碑](PLAN.md) · [验收记录](docs/cloud/QA.md) · [上游跟踪](UPSTREAM.md)

<sub>应用未经 Apple 公证，首次打开可能被系统拦截。请核对下载来源和校验值，再参考 <a href="https://support.apple.com/zh-cn/102445">Apple 的打开说明</a>。</sub>

<sub>基于 <a href="https://github.com/anomalyco/hex">Hex</a> 的 Blood 分支改编 · <a href="./LICENSE">MIT 许可</a> · <a href="./THIRD_PARTY_NOTICES.md">第三方声明</a></sub>

<sub>插图是以《BanG Dream! It's MyGO!!!!!》丰川祥子为原型的同人创作，项目与原作官方无关。</sub>
