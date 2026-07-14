---
name: use-wsl-bash
description: Route shell work through WSL bash from Codex Desktop when PowerShell is the exposed shell. Use when the user asks for native WSL/bash behavior, mentions WSL, Ubuntu, Linux shell, PowerShell wrapper problems, quoting/globbing/path issues, Codex CLI working better in WSL, or needs builds, tests, package managers, or scripts to run in a Linux environment while Desktop still starts commands through PowerShell.
---

# Use WSL Bash

## Overview

Prefer WSL bash for substantive shell work while keeping Codex Desktop's outer PowerShell invocation thin. Use the bundled helper for multi-line commands, repository inspection, builds, tests, package managers, and shell pipelines.

The helper maps Windows drive paths and WSL UNC paths to Linux paths, selects the matching WSL distribution when possible, and stops if it cannot enter the requested working directory. It does not change the Codex tool transport; it standardizes a reliable PowerShell-to-WSL handoff.

## Quick Start

Run substantive commands through:

```powershell
& "$env:USERPROFILE\.codex\skills\use-wsl-bash\scripts\wsl-run.ps1" -Command @'
pwd
rg --files
'@
```

Use the current Codex `workdir` normally. The helper supports Windows drive paths, native Linux paths, and WSL shares such as `\\wsl.localhost\<distro>\...` and `\\wsl$\<distro>\...`.

To select a distribution explicitly:

```powershell
& "$env:USERPROFILE\.codex\skills\use-wsl-bash\scripts\wsl-run.ps1" -Distro Ubuntu-22.04 -Command @'
node --version
npm test
'@
```

## Workflow

1. Check WSL once if availability or distribution is unknown:

```powershell
wsl.exe --status
wsl.exe -l -q
```

2. Use `wsl-run.ps1` for exploration, builds, tests, package managers, scripts, and commands with pipes, quotes, globbing, or environment variables.

3. Keep command logic inside the bash here-string. Avoid PowerShell pipelines, glob expansion, interpolation, and chained statements except for invoking the helper.

4. Continue using Codex-native tools for their own jobs. Use `apply_patch` for manual file edits, GitHub tools for GitHub mutations, and the relevant artifact skills for documents, spreadsheets, and PDFs.

5. Run verification in WSL when the project expects Linux behavior. Examples include `npm test`, `pnpm test`, `pytest`, `cargo test`, `go test ./...`, and `make test`.

## Command Patterns

Prefer a literal here-string for multi-line commands:

```powershell
& "$env:USERPROFILE\.codex\skills\use-wsl-bash\scripts\wsl-run.ps1" -Command @'
set -euo pipefail
pwd
rg "TODO|FIXME" .
'@
```

Use `-Cwd` when the intended directory differs from the Codex tool `workdir`:

```powershell
& "$env:USERPROFILE\.codex\skills\use-wsl-bash\scripts\wsl-run.ps1" -Cwd "C:\path\to\repo" -Command @'
git status --short
'@
```

Native Linux paths are also accepted:

```powershell
& "$env:USERPROFILE\.codex\skills\use-wsl-bash\scripts\wsl-run.ps1" -Cwd "/home/user/project" -Command @'
git status --short
'@
```

For a one-off trivial command, direct WSL is acceptable:

```powershell
wsl.exe --exec bash -lc "uname -a"
```

## Path and Environment Notes

- Convert Windows drive paths with the selected distribution's `wslpath`; a default WSL configuration maps `C:\path\to\repo` to `/mnt/c/path/to/repo`.
- When a WSL command needs a Windows input file, convert the file path with `wslpath -u` and read it directly through `/mnt/<drive>/...`. Do not copy the file unless the tool cannot access the mounted path or the user explicitly requests a Linux-native copy.
- Convert `\\wsl.localhost\<distro>\home\user\repo` and `\\wsl$\<distro>\home\user\repo` to `/home/user/repo` and use the distribution named by the share when `-Distro` is omitted.
- Treat an explicit `-Distro` that conflicts with a WSL UNC path as an error.
- Stop without running the requested command when the working directory cannot be entered.
- Do not assume Windows executables, Windows `node_modules`, or Windows virtual environments work correctly from WSL.
- Prefer Linux-side package installs and caches for Linux builds.
- Inspect line endings with Linux tools such as `file`, `dos2unix -ic`, or `git diff --check` when relevant.
- Set the distribution per command with `-Distro`, or set `CODEX_WSL_DISTRO` in the outer environment when a stable default is preferred.

## Fallbacks

If WSL is unavailable, the requested distribution is missing, or path mapping fails, state the problem briefly and use the least surprising PowerShell alternative only when it is safe for the task. Do not claim that a command ran in WSL when it did not.

For a WSL-only directory that the Desktop tool cannot use as `workdir`, pass its native Linux path through `-Cwd` and keep all inspection, build, and test commands inside WSL.
