# Trellis Risk Workflow

[English](README.en.md)

一套面向 Codex 的 Trellis 风险分级工作流。它保留复杂任务的规划、规范加载和质量门禁，同时让清晰、低风险的工作走更短路径。

核心变化：

- 在选择 Inline、Task-lite 或 Full Trellis 前执行 Clarity Gate。
- 仅在目标、范围、约束或验收存在实质歧义时自动进入 `trellis-grill`。
- `trellis-grill` 每次只问一个高价值问题，直到用户确认。
- Spec 更新只在产生可复用知识时执行。
- Task 完成、归档和日志记录不会隐式提交代码。
- 通过版本化 adapter 保留新版 Trellis 能力，而不是永久覆盖一份旧模板。

## 兼容范围

| 组件 | 支持范围 |
|---|---|
| Trellis | `0.5.19`、`0.6.7` |
| 平台 | Codex |
| PowerShell | 7+ |
| Python launcher | Windows `py -3` |

安装器严格检查 Trellis 版本、上游模板哈希和已发布 adapter 哈希。未适配的新版本会直接停止，不会通过扩大白名单假装兼容。

## 工作原理

```text
core/risk-policy.md                 与 Trellis 版本无关的行为合同
core/.agents/skills/trellis-grill/  项目本地 skill，不由 Trellis update 管理
adapters/<version>/adapter.json     对应版本的上游模板哈希
adapters/<version>/overlay/         基于该版本模板适配后的文件
```

目标项目里的 `.trellis/` 是安装结果，`core/` 和 `adapters/` 才是本项目源码。安装器不会修改 `.trellis/.template-hashes.json`。

## 安装

先安装一个受支持的 Trellis 版本并初始化目标项目：

~~~powershell
npm install -g @mindfoldhq/trellis@0.6.7
cd D:\projects\your-project
trellis init --codex --yes --user your-name
~~~

Codex 0.129+ 还需要在全局 `~/.codex/config.toml` 中启用 `features.hooks = true`，并在 Codex 中运行一次 `/hooks` 批准项目的 `UserPromptSubmit` hook。

克隆并安装：

~~~powershell
git clone https://github.com/<your-account>/trellis-risk-workflow.git
pwsh -File .\trellis-risk-workflow\scripts\install.ps1 `
  -ProjectPath D:\projects\your-project
~~~

备份和安装状态保存在目标项目的 `.trellis/.risk-workflow/`。

## Trellis 升级

不要使用 `trellis update --force`。升级时先生成新版副本，再运行适配器：

~~~powershell
cd D:\projects\your-project
trellis update --dry-run
trellis update --create-new

pwsh -File D:\projects\trellis-risk-workflow\scripts\adapt.ps1 `
  -ProjectPath D:\projects\your-project
~~~

如果 `trellis update` 明确报告待执行的 breaking migration，先审查迁移说明，再使用 `trellis update --create-new --migrate`。adapter 负责工作流语义，不替代 Trellis 自己的目录重命名或删除迁移。

`adapt.ps1` 会：

1. 读取目标项目的 `.trellis/.version`。
2. 选择完全匹配的 adapter。
3. 接受该版本原始模板或任一已发布旧 adapter 的准确文件哈希。
4. 备份将被替换的文件。
5. 安装新 adapter 并运行行为验证。

如果文件包含未发布的本地修改，适配会在写入前停止。人工比较备份和 `.new` 后，只有明确接受覆盖时才使用 `-Force`。

如果新 Trellis 版本尚无 adapter，命令会报告不支持版本。此时保留 `.new`，等待兼容版本或按下一节制作 adapter，不要直接修改兼容白名单。

## 为新版 Trellis 制作 adapter

先用新版 Trellis 初始化一个干净的临时项目，然后生成 adapter 脚手架：

~~~powershell
npm install -g @mindfoldhq/trellis@<new-version>
New-Item -ItemType Directory -Path D:\temp\clean-trellis-project
Set-Location D:\temp\clean-trellis-project
trellis init --codex --yes --user adapter-maintainer

Set-Location D:\projects\trellis-risk-workflow
pwsh -File .\scripts\prepare-upgrade.ps1 `
  -TemplateProjectPath D:\temp\clean-trellis-project `
  -FromVersion 0.6.7
~~~

脚本会复制新版原始模板、记录准确 base hash，但不会自动把新版本加入支持列表。维护者随后需要：

1. 按 `core/risk-policy.md` 将风险分流语义移植到新 overlay。
2. 保留新版 Trellis 新增的 workflow、channel、planning artifact 等能力。
3. 在 `manifest.json` 注册 adapter。
4. 运行完整测试。
5. 更新文档和 changelog 后再发布。

完整操作和冲突判定见 [`docs/upgrade.md`](docs/upgrade.md)。

## 验证与测试

~~~powershell
pwsh -File .\scripts\verify.ps1 `
  -ProjectPath D:\projects\your-project

pwsh -File .\scripts\test-package.ps1

pwsh -File .\scripts\test-upgrade.ps1 `
  -FromVersion 0.5.19 `
  -ToVersion 0.6.7
~~~

本地包测试覆盖当前已安装 Trellis 版本的正常安装、幂等、hook 去重、冲突阻断、`-Force` 备份和跨版本 adapter 替换。升级测试会在临时目录安装两个 CLI 版本并执行真实 `trellis update`。GitHub Actions 分别测试所有声明支持的版本及升级链。

## 不会复制的项目状态

- `.trellis/tasks/`
- `.trellis/.runtime/`
- `.trellis/.developer`
- `.trellis/workspace/`
- 业务项目自己的 `.trellis/spec/`

## 许可证与来源

本项目包含基于 [Mindfold Trellis](https://github.com/mindfold-ai/trellis) 受支持版本修改的模板。上游与本项目均采用 [GNU AGPL-3.0-only](LICENSE)。修改说明见 [NOTICE.md](NOTICE.md)。
