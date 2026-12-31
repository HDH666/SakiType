# 开发手册

首版目标为 Apple silicon macOS 15+。安装 Xcode Command Line Tools 和 Homebrew 的 opus、openssl@3。Blood 固定 0.0.28，官方包由安装脚本校验摘要。构建只读取本机的头文件和静态库。

## 工作方式

升级依赖或排查识别服务协议变化时，先查[上游跟踪记录](../../UPSTREAM.md)。

从 git status -sb、git log --oneline blood..HEAD 和 PLAN.md 开始。优先提交可独立验证的依赖，其次做裁剪和接线。每次提交前检查 git diff --cached --stat 和 git diff --cached --check。删除批次单独提交，便于用 git show 和 git restore --source 按文件找回共享逻辑。不要重写已交付历史或推送到上游仓库。

## 云端识别模块离线验证

在仓库根目录完成下方开发环境初始化后运行。所有报文和音频使用合成数据。正式回归使用整包验证脚本。

```sh
bash scripts/native.sh
BLOOD_TOOLCHAIN=local .toolchain/blood-0.0.28 test libs/voice/*_tests.blood cmd/hex/*_tests.blood
```

协议、配置和状态机测试在 libs/voice。通过真实静态库处理合成音频和模拟握手的用例在 cmd/hex。详见 [迁移与回退](BLOOD.md)。

## 开发环境

```sh
brew install opus openssl@3
bash scripts/install-toolchain.sh
bash scripts/bootstrap.sh
bash scripts/native.sh
BLOOD_TOOLCHAIN=local .toolchain/blood-0.0.28 check
```

静态检查不等于链接成功。开发包与原 Hex 分开。本机运行不需要配置开发者证书。


## 整包验证

运行 bash scripts/test.sh，产物写入 .build/test/Hex Cloud.app，保留当前已授权的日用包。脚本按顺序验证原生接口、Blood 云端识别客户端、DSP 和个人自用应用包。测试只选择本项目的用例，避免将整个上游 pkg 工作区测试作为产品验收。首次构建需联网下载依赖，之后可重复使用编译缓存。

运行 `bash scripts/build.sh` 构建，再用 `open ".build/Hex Cloud.app"` 启动。日用包和测试包都复用本机配置。不要同时启动两个包。

## 本地签名身份

本机使用登录钥匙串内的 Hex Cloud Local Development 代码签名身份。配置文件 `~/Library/Application Support/Hex Cloud/signing-identity` 仅保存该证书的 40 位十六进制 SHA-1 指纹，用于选择证书。私钥保留在钥匙串中。日常只运行原构建命令，清理 .build 不影响证书。

构建后用 `codesign -dr - ".build/Hex Cloud.app"` 查看指定要求，两次构建应保留相同的应用标识和叶证书指纹。切换签名身份后先确认第一版辅助功能已授权、快捷键正常，再重建、重启并检查第二版授权与实际事件监听。只检查签名不足以证明授权保留。

未配置身份的机器或显式使用 `--unsigned` 时保留链接器临时签名，更新后可能需要重新授权。已有配置但签名失败时，先检查钥匙串中的证书及私钥。不要用临时签名覆盖已授权的日用包。

### 本地识别配置

日用包在 `~/Library/Application Support/Hex Cloud/voice-buddy.json` 读写凭据。该文件为明文，同一用户下的程序可能读取。不要将它或内容复制到日志、问题报告或仓库。设置页的清除配置只删除这个文件，保留签名证书与指纹配置。运行 `bash scripts/test.sh` 会用合成数据检查文件权限、读写、非正常路径与清除行为，同时检查应用包未捆绑 XPC 服务。
