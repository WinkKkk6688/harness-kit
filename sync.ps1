# sync.ps1 — Harness Kit 通用双远端同步（供人和 AI 共用）
# 收尾同步： .\sync.ps1 "更新：XX项目进展"
# 仅拉取：   .\sync.ps1 -PullOnly
# 只推某端： .\sync.ps1 -Remote gitee
# 认证用本机 git credential（GitHub 用 gh，Gitee 用 token 用户名 oauth2），令牌不进本文件。

param(
  [string]$Message = "update harness",
  [switch]$PullOnly,
  [string]$Remote = ""
)

$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8

# 找 git
$git = (Get-Command git -ErrorAction SilentlyContinue).Source
if (-not $git) {
  $cand = "C:\Program Files\Git\cmd\git.exe"
  if (Test-Path $cand) { $git = $cand } else { Write-Error "未找到 git"; exit 1 }
}
$env:Path = (Split-Path $git) + ";" + $env:Path

Set-Location $PSScriptRoot

# 读配置（代理）
$proxy = ""
$cfgPath = Join-Path $PSScriptRoot "config.json"
if (Test-Path $cfgPath) {
  try {
    $cfg = Get-Content $cfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($cfg.github_proxy) { $proxy = $cfg.github_proxy }
  } catch {
    Write-Warning "config.json 读取失败：$($_.Exception.Message)"
  }
}
if ($proxy) { $env:HTTPS_PROXY = $proxy; $env:HTTP_PROXY = $proxy }

# 探测远端
$allRemotes = @(& $git remote 2>$null)
$targets = @()
if ($Remote) {
  if ($allRemotes -contains $Remote) { $targets = @($Remote) }
  else { Write-Error "远端 $Remote 不存在。现有：$($allRemotes -join ', ')"; exit 1 }
} else {
  $targets = @($allRemotes | Where-Object { $_ -in @('origin','github','gitee') })
  if (-not $targets -or $targets.Count -eq 0) { $targets = $allRemotes }
}
if (-not $targets -or $targets.Count -eq 0) {
  Write-Error "未配置任何远端。先 git remote add origin <URL>"; exit 1
}
Write-Host ">>> 目标远端：$($targets -join ', ')"

if ($PullOnly) {
  foreach ($r in $targets) {
    Write-Host ">>> 从 $r 拉取..."
    & $git pull --rebase $r main 2>&1 | Out-Host
    if ($LASTEXITCODE -ne 0) { Write-Warning "$r 拉取失败（不影响其它远端）" }
  }
  exit 0
}

Write-Host ">>> 提交本地改动..."
& $git add -A 2>&1 | Out-Null
$changes = (& $git status --porcelain 2>$null | Out-String).Trim()
if ($changes) {
  & $git commit -m $Message 2>&1 | Out-Host
  if ($LASTEXITCODE -ne 0) { Write-Error "提交失败"; exit 1 }
} else { Write-Host "（无改动可提交）" }

$fail = 0
foreach ($r in $targets) {
  Write-Host ""
  Write-Host "========== 远端 $r =========="
  Write-Host ">>> 拉取/rebase ($r)..."
  & $git pull --rebase $r main 2>&1 | Out-Host
  if ($LASTEXITCODE -ne 0) { Write-Warning "$r rebase 失败，跳过推送"; $fail++; continue }
  Write-Host ">>> 推送 ($r)..."
  & $git push $r main 2>&1 | Out-Host
  if ($LASTEXITCODE -ne 0) { Write-Warning "$r 推送失败"; $fail++ }
}

if ($fail -gt 0) { Write-Warning "有 $fail 个远端操作未成功，见上方日志。" }
else { Write-Host ">>> 全部远端同步完成。" -ForegroundColor Green }
exit 0
