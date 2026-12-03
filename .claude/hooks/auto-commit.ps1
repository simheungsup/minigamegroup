# Stop hook: at the end of every Claude response, commit all changes and push to origin.
# Silently does nothing when git is missing, the folder is not a repo, or nothing changed.
$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8

$dir = $env:CLAUDE_PROJECT_DIR
if (-not $dir) { $dir = Split-Path (Split-Path $PSScriptRoot) }
Set-Location -LiteralPath $dir

# git may be installed after this session started, so also check default install paths
$git = (Get-Command git -ErrorAction SilentlyContinue).Source
if (-not $git) {
  foreach ($p in @("$env:ProgramFiles\Git\cmd\git.exe", "$env:LOCALAPPDATA\Programs\Git\cmd\git.exe")) {
    if (Test-Path $p) { $git = $p; break }
  }
}
if (-not $git) { exit 0 }

& $git rev-parse --is-inside-work-tree 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) { exit 0 }

$status = & $git status --porcelain 2>$null
if (-not $status) { exit 0 }

& $git add -A 2>$null
$files = @(& $git -c core.quotepath=off diff --cached --name-only 2>$null)
if ($files.Count -eq 0) { exit 0 }

$list = ($files | Select-Object -First 5) -join ', '
if ($files.Count -gt 5) { $list += ', ...' }
$msg = "Auto-commit: $($files.Count) file(s) - $list"
& $git commit -q -m $msg 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) { exit 0 }

$pushed = 'no remote'
if (@(& $git remote 2>$null) -contains 'origin') {
  & $git push -q -u origin HEAD 2>$null | Out-Null
  $pushed = if ($LASTEXITCODE -eq 0) { 'pushed to origin' } else { 'push failed' }
}

$out = @{ systemMessage = "[auto-commit] $($files.Count) file(s) committed, $pushed" } | ConvertTo-Json -Compress
Write-Output $out
exit 0
