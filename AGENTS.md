# SakiType 开发约定

在本仓库工作的开发者与编码助手先读 [产品需求](docs/cloud/PRD.md)、[里程碑](PLAN.md) 和 [架构决策](docs/cloud/ARCHITECTURE.md)。[上游说明](docs/cloud/UPSTREAM-AGENTS.md)仅用于理解 Blood Hex。日常构建以本项目开发手册为准。

## 开始前

1. 查看 git status -sb 和 git diff --stat。保留其他人的未提交改动。以 PLAN.md 当前里程碑为起点，指出本次需求编号、影响模块和验收方法。
2. 先找现有实现。听写从 cmd/sakitype/main.blood 和 libs/host/desktop.blood 开始。设置与历史在 libs/host/mac/settings，菜单在 libs/host/mac/menu.m。浮窗使用 src/hud、src/hud/dot_scope.blood 和 shaders/hud.metal。
3. 新需求写入 PRD，跨模块改动先在架构文档说明依赖、失败路径和回退方式。区分用户要求、建议默认值和待实测事实。小修复补回归用例即可。

## 修改边界

- 基线固定在 anomalyco/hex 的 blood 分支。保留 Blood 原生渲染、动画和交互。云端识别客户端的业务规则只用 Blood，见 docs/cloud/BLOOD.md。宿主只封装系统与原生库接口。保留上游版权与静态库许可。
- 业务逻辑用 Blood。src 保持无 .Net 权限，只有 src/host 可触及 host。只有 cmd/sakitype 装配网络实现。禁止修改自动同步的 pkg。每个 .blood、.m、.c 文件最多 800 行。遵循上游所有权、服务、颜色和行格式约定。
- 功能接入、默认值改动和旧代码删除分开审查。先列依赖与替代路径，在独立提交中裁剪。每轮检查 git diff --stat 和 git diff --check，避免连带移除共享 UI、测试、CI、许可或构建脚本。
- 不读取原 Hex 或其他应用的凭据和录音。测试使用合成数据和本地模拟服务。真实注册、配置导入与送音频须由用户主动启用。不要提交或记录凭据、录音、识别正文、个人路径。
- 独立应用标识、设置、历史与更新来源。不能覆盖已安装的 Hex。个人自用版直接构建和启动，不要求开发者证书、手动签名或公证。已配置本地自签名身份时必须复用并校验，签名失败不得自动降级。不要自动改钥匙串、授权、系统快捷键或用户音量。

## 交付

Git 提交标题与正文使用中文，按功能或可回退的变更单元提交。保留上游历史。

按 [开发手册](docs/cloud/DEVELOPMENT.md) 运行受影响范围的检查，记录 [验收表](docs/cloud/QA.md) 对应用例结果。失败、跳过、实机未测都要写清。更新 PLAN.md 的里程碑证据和下一步。不得把库单测通过当成桌面听写可用。
