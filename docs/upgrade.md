# Trellis 升级与 Adapter 维护

本文区分两种操作：使用者升级自己的 Trellis 项目，以及维护者为新的 Trellis 版本发布 adapter。

## 使用者升级项目

### 1. 保存当前状态

先提交或自行备份目标项目中的业务代码和 Trellis 配置。`trellis-risk-workflow` 会创建自己的文件备份，但不会替代项目级版本管理。

### 2. 预览并生成上游副本

```powershell
trellis update --dry-run
trellis update --create-new
```

不要使用 `trellis update --force`。`.new` 文件用于人工查看新版上游变化，不会被本项目当作可信输入自动覆盖本地修改。

如果输出明确提示 breaking migration，审查迁移说明后运行 `trellis update --create-new --migrate`。版本 adapter 不处理 Trellis 自己的目录重命名或删除迁移。

### 3. 应用匹配 adapter

```powershell
pwsh -File D:\projects\trellis-risk-workflow\scripts\adapt.ps1 `
  -ProjectPath D:\projects\your-project
```

脚本根据 `.trellis/.version` 选择 adapter，并按以下顺序判断每个文件：

| 当前目标文件 | 动作 |
|---|---|
| 已等于当前 adapter 输出 | 保持不变 |
| 等于当前 Trellis 原始模板 hash | 安装当前 adapter |
| 等于任一旧版已发布 adapter 输出 | 执行跨版本升级 |
| 其他内容 | 停止并报告本地修改冲突 |

`-Force` 只适用于人工确认要丢弃冲突文件内容的情况。覆盖前仍会写入 `.trellis/.risk-workflow/backups/`。

### 4. 验证与回滚

```powershell
pwsh -File D:\projects\trellis-risk-workflow\scripts\verify.ps1 `
  -ProjectPath D:\projects\your-project
```

验证失败时不要继续提交。安装状态中的 `backupPath` 指向本轮备份；人工比较并恢复需要的文件，然后重新运行验证。

## 维护者适配新版 Trellis

### 1. 创建干净模板项目

```powershell
npm install -g @mindfoldhq/trellis@<new-version>
New-Item -ItemType Directory D:\temp\trellis-<new-version>
Set-Location D:\temp\trellis-<new-version>
trellis init --codex --yes --user adapter-maintainer
```

必须使用刚初始化且未修改的项目。`prepare-upgrade.ps1` 会比较实际文件与 `.trellis/.template-hashes.json`，检测到修改就停止。

### 2. 生成 adapter 脚手架

```powershell
Set-Location D:\projects\trellis-risk-workflow
pwsh -File .\scripts\prepare-upgrade.ps1 `
  -TemplateProjectPath D:\temp\trellis-<new-version> `
  -FromVersion <last-supported-version>
```

脚本会：

- 读取上一 adapter 的受管目标清单。
- 从新版干净项目复制对应模板。
- 记录每个文件的准确上游 SHA-256。
- 创建 `adapters/<new-version>/adapter.json` 和 `overlay/`。
- 不修改 `manifest.json`，避免未经验证就声明兼容。

### 3. 移植行为，而不是复制旧文件

以 `core/risk-policy.md` 为合同，在新 overlay 上重新实现：

- Clarity Gate 在路线选择之前。
- 只有实质歧义触发 `trellis-grill`。
- Inline、Task-lite、Full Trellis 风险分流。
- Spec 更新按长期价值触发。
- Phase 3.4 是 delivery handoff。
- Commit、archive 和 journal 不隐式提交代码。

以新版文件为基础，只修改实现上述行为所需的段落。不要把旧版 `workflow.md` 整份复制到新版目录。

### 4. 审查新版能力

逐项查看 Trellis release notes 和模板差异，确认新版增加的内容仍存在，例如：

- workflow templates 与平台标签
- planning artifacts 和 task tree 合同
- channel runtime 与 bundled agents
- context injection、memory 和 hook 行为
- 新平台或新的配置字段

如果新版删除或重命名了受管目标，先判断该行为能否放入 `core/` 项目本地文件；不能时再调整 adapter 的目标清单。

### 5. 注册并测试

完成移植后才修改 `manifest.json`：

- `compatibility.trellisVersions`
- `adapters`

然后运行：

```powershell
pwsh -File .\scripts\test-package.ps1
```

CI 必须为每个声明支持的 Trellis 版本分别运行测试。禁止只修改版本白名单或复制 base hash 后直接发布。

### 6. 发布检查表

- Adapter base hash 来自干净项目。
- `core/risk-policy.md` 的行为合同全部落到新版 overlay。
- 新版 Trellis 能力没有被旧模板覆盖。
- 安装、幂等、hook 去重、冲突阻断和 `-Force` 备份通过。
- 跨版本 adapter 替换通过。
- README、NOTICE 和 CHANGELOG 已更新。
- 未包含 task、runtime、developer、journal 或业务项目 spec。
