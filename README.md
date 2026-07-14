# Codex WSL Bridges

Small, deterministic Skills for using Windows-native Codex Desktop with projects and toolchains inside WSL.

Tested with Windows-native Codex Desktop, WSL 2, and Ubuntu 22.04.

## Why

Windows-native Codex Desktop can run Linux commands through WSL, but two practical gaps remain:

1. PowerShell is still the outer command transport even when the project lives in WSL.
2. Desktop previews may fail for `/home/...` and WSL UNC files even though Windows can read them.

This repository addresses those gaps without switching the Desktop agent to WSL mode.

## Skills

### `use-wsl-bash`

Route substantive shell work through native WSL Bash while keeping the outer PowerShell invocation thin. It handles Windows drive paths, WSL UNC paths, Linux paths, distribution selection, and working-directory failures.

### `publish-wsl-preview`

Expose WSL images, PDFs, and generated artifacts through a Windows drive-letter path. It prefers a zero-copy `net use` mapping and copies into the current Codex visualization directory only when mapping is unavailable or `-ForceCopy` is requested.

Windows input files do not need another bridge in normal workflows. Convert `C:\...` with `wslpath -u` and let WSL read the file directly through `/mnt/<drive>/...`.

## Requirements

- Windows 10 or Windows 11
- WSL 2 with at least one Linux distribution
- Windows-native Codex Desktop
- Windows PowerShell 5.1 or PowerShell 7+

The preview bridge creates a non-persistent mapping on demand. It prefers `W:`, then `V:`, `U:`, `T:`, and `S:` and never replaces an occupied drive letter.

## Install

From Windows PowerShell in the repository:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\install.ps1
```

Existing Skills are skipped by default. Replace them with the repository versions using:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\install.ps1 -Force
```

Install only one Skill when needed:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\install.ps1 `
  -Skills publish-wsl-preview
```

From WSL Bash:

```bash
powershell.exe -NoProfile -ExecutionPolicy Bypass \
  -File "$(wslpath -w "$PWD")\\scripts\\install.ps1"
```

Restart Codex Desktop after installation. The default destination is:

```text
C:\Users\<user>\.codex\skills\
```

Manual installation is also possible by copying the Skill directories under `skills/` into `%USERPROFILE%\.codex\skills\`.

## Use

Ask Codex naturally:

```text
Use $use-wsl-bash to run this build in native WSL Bash.
Use $publish-wsl-preview to show /home/user/project/output.png.
```

Run Bash commands while preserving the project directory:

```powershell
& "$env:USERPROFILE\.codex\skills\use-wsl-bash\scripts\wsl-run.ps1" -Command @'
pwd
git status --short
'@
```

Publish a WSL image or PDF directly:

```powershell
& "$env:USERPROFILE\.codex\skills\publish-wsl-preview\scripts\publish-wsl-preview.ps1" `
  -Source "/home/user/project/output.png" `
  -Distro "Ubuntu-22.04"
```

Force the copy fallback:

```powershell
& "$env:USERPROFILE\.codex\skills\publish-wsl-preview\scripts\publish-wsl-preview.ps1" `
  -Source "/home/user/project/output.png" `
  -ForceCopy
```

The preview script returns compact JSON containing a ready-to-emit `markdown` value.

## How Preview Publishing Works

1. Reuse an existing drive mapped to `\\wsl.localhost\<distro>` when available.
2. Otherwise map the first free preferred drive with `/persistent:no`.
3. Return a forward-slash Markdown path such as `W:/home/user/project/output.png`.
4. If mapping fails, copy a content-addressed file into the current Codex visualization directory.

The script does not emit `file:` URIs, protocol-relative UNC URLs, or overwrite existing drive mappings.

## Known Limitations

- Drive mappings last for the Windows login session and may need to be recreated after sign-in.
- Some future Desktop sandbox configuration may hide mapped drives; use `-ForceCopy` in that case.
- Paths containing spaces or non-ASCII characters may depend on the Desktop Markdown renderer. The content-addressed copy fallback uses a sanitized filename.
- The visualization directory and `CODEX_THREAD_ID` are observed Desktop behavior rather than a documented stable API, so the script also falls back to `%TEMP%`.

## Uninstall

```powershell
Remove-Item "$env:USERPROFILE\.codex\skills\use-wsl-bash" -Recurse
Remove-Item "$env:USERPROFILE\.codex\skills\publish-wsl-preview" -Recurse
```

Remove a preview mapping when it is no longer wanted:

```powershell
net use W: /delete
```

## License

MIT License. Copyright (c) 2026 Qilinn-Robotics.

---

# Codex WSL 适配 Skills

这是一组用于 Windows 原生 Codex Desktop 与 WSL 项目、工具链协作的确定性 Skills。

目前已在 Windows 原生 Codex Desktop、WSL 2 和 Ubuntu 22.04 中完成测试。

## 解决的问题

Windows 原生 Codex Desktop 可以通过 WSL 运行 Linux 命令，但仍存在两个实际问题：

1. 即使项目位于 WSL，外层命令传输仍是 PowerShell。
2. Windows 可以读取 WSL 文件，但 Desktop 可能无法预览 `/home/...` 或 WSL UNC 路径中的产物。

本仓库在不切换 Desktop Agent 到 WSL 模式的情况下解决这两个问题。

## Skills

### `use-wsl-bash`

将主要 Shell 工作转交给原生 WSL Bash，同时保持外层 PowerShell 调用简单。它负责处理 Windows 盘符路径、WSL UNC 路径、Linux 路径、发行版选择和工作目录失败。

### `publish-wsl-preview`

通过 Windows 盘符路径显示 WSL 中的图片、PDF 和生成产物。它优先使用零复制 `net use` 映射；只有映射不可用或显式传入 `-ForceCopy` 时，才复制到当前 Codex 可视化目录。

正常工作流中的 Windows 输入文件不需要额外桥接。使用 `wslpath -u` 转换 `C:\...`，然后让 WSL 直接通过 `/mnt/<盘符>/...` 读取即可。

## 环境要求

- Windows 10 或 Windows 11
- 至少安装一个 Linux 发行版的 WSL 2
- Windows 原生 Codex Desktop
- Windows PowerShell 5.1 或 PowerShell 7+

预览桥接会按需创建非持久化映射。它依次尝试 `W:`、`V:`、`U:`、`T:`、`S:`，不会替换已占用的盘符。

## 安装

在仓库的 Windows PowerShell 中运行：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\install.ps1
```

默认会跳过已经存在的 Skills。使用仓库版本替换现有 Skills：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\install.ps1 -Force
```

只安装一个 Skill：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\install.ps1 `
  -Skills publish-wsl-preview
```

从 WSL Bash 安装：

```bash
powershell.exe -NoProfile -ExecutionPolicy Bypass \
  -File "$(wslpath -w "$PWD")\\scripts\\install.ps1"
```

安装后重启 Codex Desktop。默认安装目录为：

```text
C:\Users\<用户名>\.codex\skills\
```

也可以手动把 `skills/` 下的 Skill 目录复制到 `%USERPROFILE%\.codex\skills\`。

## 使用方法

可以直接向 Codex 提出：

```text
使用 $use-wsl-bash 在原生 WSL Bash 中运行构建。
使用 $publish-wsl-preview 显示 /home/user/project/output.png。
```

保持项目目录并运行 Bash 命令：

```powershell
& "$env:USERPROFILE\.codex\skills\use-wsl-bash\scripts\wsl-run.ps1" -Command @'
pwd
git status --short
'@
```

直接发布 WSL 图片或 PDF：

```powershell
& "$env:USERPROFILE\.codex\skills\publish-wsl-preview\scripts\publish-wsl-preview.ps1" `
  -Source "/home/user/project/output.png" `
  -Distro "Ubuntu-22.04"
```

强制使用复制兜底：

```powershell
& "$env:USERPROFILE\.codex\skills\publish-wsl-preview\scripts\publish-wsl-preview.ps1" `
  -Source "/home/user/project/output.png" `
  -ForceCopy
```

预览脚本会返回紧凑 JSON，其中包含可以直接输出的 `markdown` 字段。

## 预览发布流程

1. 如果已经存在指向 `\\wsl.localhost\<发行版>` 的映射盘，则直接复用。
2. 否则使用 `/persistent:no` 映射第一个空闲的候选盘符。
3. 返回类似 `W:/home/user/project/output.png` 的正斜杠 Markdown 路径。
4. 如果映射失败，则把带内容哈希的文件复制到当前 Codex 可视化目录。

脚本不会输出 `file:` URI、协议相对 UNC URL，也不会覆盖已有的盘符映射。

## 已知限制

- 映射盘只在当前 Windows 登录会话中有效，重新登录后可能需要再次创建。
- 未来的 Desktop 沙箱配置可能无法看到映射盘，此时使用 `-ForceCopy`。
- 包含空格或非 ASCII 字符的路径可能受 Desktop Markdown 渲染器影响；内容哈希复制兜底会使用清理后的文件名。
- 可视化目录和 `CODEX_THREAD_ID` 是当前观察到的 Desktop 行为，并非已公开的稳定 API，因此脚本还会回退到 `%TEMP%`。

## 卸载

```powershell
Remove-Item "$env:USERPROFILE\.codex\skills\use-wsl-bash" -Recurse
Remove-Item "$env:USERPROFILE\.codex\skills\publish-wsl-preview" -Recurse
```

如果不再需要预览映射盘，可执行：

```powershell
net use W: /delete
```

## 开源许可证

本项目使用 MIT License。Copyright (c) 2026 Qilinn-Robotics。
