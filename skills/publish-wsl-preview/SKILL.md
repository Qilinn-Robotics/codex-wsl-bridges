---
name: publish-wsl-preview
description: Publish images, PDFs, and other local artifacts produced inside WSL so Windows-native Codex Desktop can open or preview them. Use when a /home/... file, WSL UNC path, image, PDF, report, or generated artifact must be shown in Codex Desktop and direct WSL links fail.
---

# Publish WSL Preview

Expose a WSL artifact through a Windows drive-letter path. Prefer a zero-copy WSL network-drive mapping and copy into the current Codex visualization directory only as a fallback.

## Workflow

1. Resolve the artifact to an absolute WSL path.
2. Run `scripts/publish-wsl-preview.ps1` from Windows PowerShell:

   ```powershell
   & "$env:USERPROFILE\.codex\skills\publish-wsl-preview\scripts\publish-wsl-preview.ps1" `
     -Source "/home/user/project/output.png"
   ```

3. Parse the returned JSON.
4. Emit the value of `markdown` exactly in the final response.
5. If the user reports that a mapped-drive preview failed, rerun with `-ForceCopy` and emit the new `markdown` value.

Pass `-Distro Ubuntu-22.04` when the intended distribution is not the WSL default. Pass `-CopyDestination C:\path\to\directory` only when the user explicitly wants a particular Windows destination.

## Rules

- Prefer mapped drive letters `W:`, `V:`, `U:`, `T:`, then `S:`.
- Never replace or disconnect an occupied drive letter.
- Use forward slashes in Markdown paths.
- Do not emit `file:` URIs or protocol-relative UNC URLs.
- Treat images as inline Markdown and PDFs or other files as clickable links.
- Keep the copied fallback content-addressed to avoid stale desktop previews.
- Do not copy when the source is already a readable Windows path unless `-ForceCopy` is requested.

## Script Output

The script emits one compact JSON object with `mode`, `windows_path`, `markdown_path`, `markdown`, `copied`, and mapping details when applicable.
