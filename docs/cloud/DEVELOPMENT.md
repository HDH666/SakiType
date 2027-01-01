# 开发手册

首版目标为 Apple silicon macOS 15+。安装 Xcode Command Line Tools 和 Homebrew 的 openssl@3。Blood 固定 0.0.29，官方包由安装脚本校验摘要。构建只读取本机的头文件和静态库。

## 工作方式

升级依赖或排查识别服务协议变化时，先查[上游跟踪记录](../../UPSTREAM.md)。

从 git status -sb、git log --oneline blood..HEAD 和 PLAN.md 开始。优先提交可独立验证的依赖，其次做裁剪和接线。每次提交前检查 git diff --cached --stat 和 git diff --cached --check。删除批次单独提交，便于用 git show 和 git restore --source 按文件找回共享逻辑。不要重写已交付历史或推送到上游仓库。

## 云端识别模块离线验证

在仓库根目录完成下方开发环境初始化后运行。所有报文和音频使用合成数据。正式回归使用整包验证脚本。

```sh
bash scripts/native.sh
BLOOD_TOOLCHAIN=local .toolchain/blood-0.0.29 test libs/cloud_asr/*_tests.blood cmd/sakitype/*_tests.blood
```

协议、配置和状态机测试在 libs/cloud_asr。通过真实静态库处理合成音频和模拟握手的用例在 cmd/sakitype/client_tests.blood。详见 [迁移与回退](BLOOD.md)。

## 开发环境

```sh
brew install openssl@3
bash scripts/install-toolchain.sh
bash scripts/bootstrap.sh
bash scripts/native.sh
BLOOD_TOOLCHAIN=local .toolchain/blood-0.0.29 check
```

静态检查不等于链接成功。开发包与原 Hex 分开。本机运行不需要配置开发者证书。


## 整包验证

运行 bash scripts/test.sh，产物写入 .build/test/SakiType.app，保留当前已授权的日用包。脚本按顺序验证原生接口、Blood 云端识别客户端、DSP 和个人自用应用包。测试只选择本项目的用例，避免将整个上游 pkg 工作区测试作为产品验收。首次构建需联网下载依赖，之后可重复使用编译缓存。

运行 `bash scripts/build.sh` 构建，再用 `open ".build/SakiType.app"` 启动。日用包和测试包都复用本机配置。不要同时启动两个包。

## 本地签名身份

本地签名可选。构建从 `~/Library/Application Support/SakiType/signing-identity` 读取 40 位十六进制证书指纹。维护者的日用机从构建 29 起复用 SakiType CI Signing，指纹与 resources/ci-signing.sha1 一致。其他开发者使用自己的签名配置。在同目录的 `local-signing/` 中配置 rcodesign、signing.p12 和 password 时，直接签名，无需导入钥匙串。该目录仅限本人访问，禁止提交凭据。未创建该目录时，使用钥匙串内与指纹匹配的身份。

构建后用 `codesign -dr - ".build/SakiType.app"` 查看指定要求，两次构建应保留相同的应用标识和叶证书指纹。切换签名身份后先确认第一版辅助功能已授权、快捷键正常，再重建、重启并检查第二版授权与实际事件监听。只检查签名不足以证明授权保留。

未配置身份的机器或显式使用 `--unsigned` 时保留链接器临时签名，更新后可能需要重新授权。若签名失败，请检查已配置的签名工具、证书和指纹。不要用临时签名覆盖已授权的日用包。

### 本地识别配置

日用包在 `~/Library/Application Support/SakiType/voice-buddy.json` 读写凭据。该文件为明文，同一用户下的程序可能读取。不要将它或内容复制到日志、问题报告或仓库。设置页的清除配置只删除这个文件，保留签名证书与指纹配置。运行 `bash scripts/test.sh` 会用合成数据检查文件权限、读写、非正常路径与清除行为，同时检查应用包未捆绑 XPC 服务。

## GitHub Actions 发布

[构建与发布工作流](../../.github/workflows/release.yml)在 Apple 芯片 macOS 运行器执行。仅推送形如 `v0.1` 或 `v1.2.3` 的发布标签才自动启动 CI，产物在 Actions 保留 7 天。标签必须匹配应用版本。普通提交和拉取请求不运行 CI，需要手动打包时，在 Actions → 构建与发布 → Run workflow 选择 main。手动构建使用固定签名，不需要发布说明，也不会发布 Release。

1. 更新 `resources/Info.plist` 的短版本号和递增构建号，准备 `docs/releases/<版本号>.md`，同步 README、计划和验收记录。
2. 在本地运行 `bash scripts/test.sh`，通过后将变更推送到 HDH666/SakiType 的 main。发布前确认标签指向通过测试的公开提交。此开发工作区的公开远端名为 public，origin 指向上游。
3. 以未来版本 0.2 为例，在确认目标提交后执行 `git tag -a v0.2 public/main -m '发布 SakiType 0.2'`，再执行 `git push public refs/tags/v0.2`。不要重复使用已发布的版本号。
4. 标签构建会重新执行离线测试，用固定 CI 证书签署测试完成的应用。打包脚本检查架构、标识和版本，生成并校验 DMG。独立的 Ubuntu 发布任务下载该次产物，检查 SHA-256 后创建标题为 SakiType 加版本号的 Release。只授予发布任务 contents: write，不需要上传本地证书、令牌或语音配置。
5. 核对 Release 附件，下载 DMG 和 SHA256SUMS.txt 后执行 `shasum -a 256 -c SHA256SUMS.txt`。从旧开发证书切换到发布证书时可能需要重新授权。维护者在本机与 CI 之间交替安装时应核对应用标识、签名要求和实际监听状态。

本地复查可依次执行 `bash scripts/test.sh` 与 `bash scripts/package-release.sh v0.1.1`。输出在 `artifacts/0.1.1/`。打包过程只重新签名副本，不会替换已安装应用。若外部下载临时失败，可在 Actions 重跑失败任务。若发布中断，先检查同名草稿和附件，避免重复发布。

GitHub 环境 ci-signing 仅允许 main 分支和 v* 标签。SAKITYPE_CI_P12 保存专用 PKCS#12 的 Base64，SAKITYPE_CI_PASSWORD 保存导出密码。resources/ci-signing.sha1 记录公开证书指纹。更换证书会改变应用身份。本地打包保留已配置的开发签名，未配置时使用临时签名。

SakiType 0.1 构建 27 由 [GitHub Actions](https://github.com/HDH666/SakiType/actions/runs/53067303874) 从提交 `e1ded3d` 手动构建。复现安装包请使用 `v0.1` 标签。如果本地仍保留构建 26 的旧标签，可用 `git fetch public +refs/tags/v0.1:refs/tags/v0.1` 单独更新该标签。

## 应用更新验收

构建 38 起通过 GitHub 的 [latest release 接口](https://docs.github.com/en/rest/releases/releases#get-the-latest-release) 检查正式版。新发布使用递增的 CFBundleShortVersionString 和同名 v 标签，保留 SakiType-版本-arm64.dmg、固定证书与公开可读的资产摘要。仅增加构建号不会触发更新。准备新标签时同步更新 docs/releases 下的同版本说明和首页链接。正式版放在 /Applications 或 ~/Applications 下，保持文件名 SakiType.app。

执行 bash scripts/test.sh，然后用对应标签运行 bash scripts/package-release.sh。CI 签名包再运行 bash scripts/test-update.sh。该检查在临时目录验证摘要、签名、版本、资源篡改拒绝及双向交换，用回调模拟启动成功与失败。普通离线套件不请求 GitHub。测试版若未使用维护者证书，仅能手动升级。

手工验收在菜单栏点「检查更新…」。同版应显示已是最新版。较新正式版可选「稍后」或「更新并重启」。听写、连接验证、重试录音或音量恢复中推迟提示和安装。失败时从发布页手动更新，禁止自动降级签名。
