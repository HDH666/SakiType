# SakiType 上游跟踪

维护范围为 M5 / HC-11。云端听写出现异常时，先查 Voice Buddy 的云端识别模块。按键、收音或粘贴异常查 Blood Hex。编译和官方包兼容性查 Blood。这里只记录人工核对结果，没有自动同步或定时检查。

## 版本记录

核对日期使用北京时间。SakiType 构建 10，代码基线 `a27ff83`。

| 上游 | 本项目采用的基线 | 上次核对到的位置 | 核对日期 | 结论 |
| --- | --- | --- | --- | --- |
| [Voice Buddy 云端识别模块](https://github.com/junyudev/voicebuddy/tree/dev/crates/voice-buddy) | [ccb8cb1](https://github.com/junyudev/voicebuddy/tree/ccb8cb1f633578fb4ddaa2f5745a5d5e03ac4151/crates/voice-buddy)，来自 superhex-rebrand | [dev · 0cc89f6](https://github.com/junyudev/voicebuddy/tree/0cc89f63792cc29ccaba1ccc4891c7c4c248d65d/crates/voice-buddy) | 2027-01-01 | 核心协议文件未变。长录音重试待评估 |
| [Hex 的 blood 分支](https://github.com/anomalyco/hex/tree/blood) | [69d0e77](https://github.com/anomalyco/hex/tree/69d0e77cfc80c0dfb020b4e9f9d4a659dbbc17bc) | [3fa9580](https://github.com/anomalyco/hex/compare/69d0e77cfc80c0dfb020b4e9f9d4a659dbbc17bc..3fa958023fe8577ce43b6b151f431c7f47882eec) | 2027-01-01 | 另有两次提交。按变更文件清单，未涉及下表列出的按键、采集、粘贴与浮窗文件 |
| [Blood 正式发布](https://github.com/anomalyco/blood/releases/latest) | [v0.0.29](https://github.com/anomalyco/blood/releases/tag/v0.0.29)，官方包 [e81cbcb](https://github.com/anomalyco/blood/tree/e81cbcb1b714fe58b5f7105029795fb684385674/pkg) | v0.0.29 | 2027-01-01 | 与项目固定版本一致，按正式发布跟踪 |

**采用基线**用于追溯本地行为的来源。**上次核对**用于确定下一次从哪里看起。选择性移植时记录具体改动和本地提交，保留尚未处理的差异。只看过上游不会改变应用行为。

## 云端识别模块重点

Voice Buddy 是协议参考，SakiType 不会随它发布而更新。上游路径均相对 `crates/voice-buddy/src/`。旧版 Rust 快照可在本仓库 `2c97425` 的旧客户端源码目录查阅。

| 上游文件 | 关注的行为 | 本地对应实现 |
| --- | --- | --- |
| `config.rs`、`crypto.rs` | 注册、设备绑定、配置兼容、密钥协商 | [配置](libs/cloud_asr/config.blood)、[客户端](libs/cloud_asr/client.blood)、[原生接口](libs/host/mac/voice_io.m) |
| `network.rs`、`wire.rs` | 端点、报文字段与顺序、压缩、服务错误码 | [协议](libs/cloud_asr/protocol.blood)、[客户端](libs/cloud_asr/client.blood) |
| `codec.rs` | Opus 参数、分帧、尾帧补齐 | [客户端](libs/cloud_asr/client.blood)、[原生接口](libs/host/mac/voice_io.m) |
| `session.rs`、`lib.rs` | 预览、最终结果、润色、取消、超时、重试 | [会话](libs/cloud_asr/session.blood)、[听写入口](cmd/sakitype/app.blood) |
| `tests.rs` 和测试向量 | 新增异常样例、兼容性断言 | [协议测试](libs/cloud_asr/protocol_tests.blood)、[客户端测试](cmd/sakitype/client_tests.blood) |

### 尚未采用的差异

- **待评估 · 长录音重试**。[上游 burst_options](https://github.com/junyudev/voicebuddy/blob/0cc89f63792cc29ccaba1ccc4891c7c4c248d65d/crates/voice-buddy/src/session.rs#L430-L450) 给整段上传的最终等待时间增加录音时长的 15%，总计最多 60 秒。SakiType 手动重试复用流式客户端，最终等待固定为 6 秒。若长录音重试出现超时，先用合成音频和模拟延迟复现。普通按住听写和润色计时保持独立。
- **跳过 · GPT 听写**。新增的 [ogg.rs](https://github.com/junyudev/voicebuddy/blob/0cc89f63792cc29ccaba1ccc4891c7c4c248d65d/crates/voice-buddy/src/ogg.rs) 用于 GPT 上传。云端听写继续使用原有的 Opus 封装。
- **服务端风险**。以上结论来自源码对照。服务端可能先于社区客户端变化。若突然无法注册或识别，即便上游没有提交，也要区分本地权限、网络连接和协议兼容问题。

## 其他上游

| 上游 | 重点查看 | 本地对应实现 |
| --- | --- | --- |
| Blood Hex | `src/hotkey*`、`src/audio_pipe.blood`、`src/listen*`、`src/machine.blood`、`src/hud/`、`libs/hex_host/mac/{hotkey_mac,audio_mac,paste_mac}.m` | [按键和收尾](src/dictation/shortcut.blood)、[听写入口](cmd/sakitype/app.blood)、[浮窗](src/hud)、[宿主](libs/host/mac) |
| Blood | 发布说明，尤其是 FFI、JSON、Protobuf、Snappy 和 macOS 链接变化 | [工作区](workspace.blood)、[固定版本及校验值](scripts/install-toolchain.sh)、[包同步范围](scripts/bootstrap.sh) |

## 下次如何核对

1. 发布前、升级依赖时，或出现注册失败、首字丢失、超时等问题时，打开对应上游。优先查看 [云端识别模块提交历史](https://github.com/junyudev/voicebuddy/commits/dev/crates/voice-buddy)、[Blood Hex 提交历史](https://github.com/anomalyco/hex/commits/blood) 或 Blood 正式发布页。
2. 从“上次核对”到目标提交查看差异。Voice Buddy 最初的来源分支与 dev 已分叉，首次对照使用[两个快照的直接比较](https://github.com/junyudev/voicebuddy/compare/ccb8cb1f633578fb4ddaa2f5745a5d5e03ac4151..0cc89f63792cc29ccaba1ccc4891c7c4c248d65d)。全仓差异过多时直接打开两侧的模块目录逐文件核对，也要查看新增和删除的文件。
3. 将差异标为已采用、待评估或跳过，写明理由。只移植影响当前听写体验的行为。会议、本地模型和其他识别服务不在范围内。
4. 若改代码，先补离线复现用例，再按[开发手册](docs/cloud/DEVELOPMENT.md)验证。报文变更要保留旧样例，写明新样例来源。真实连接和录音由用户主动触发，结果单列在[验收表](docs/cloud/QA.md)。
5. 更新顶部对应上游的核对日期和提交链接。没有核对的上游保留原来的日期和版本。新增记录可沿用下表。

| 核对日期 | 上游与比较范围 | 影响 | 处理决定 | 本地提交与验证结果 |
| --- | --- | --- | --- | --- |
| 2027-01-01 | Voice Buddy · ccb8cb1 → 0cc89f6 | 整段上传等待时间、GPT 上传格式 | 前者待评估，后者跳过 | 仅核对源码，未修改客户端或连接云端服务 |
