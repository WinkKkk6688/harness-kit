<#
    Harness Kit - 初始化配置生成器
    生成 config.json，并把仓库内所有占位符替换为当前用户的专属值。
#>

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8

function Write-Ok { param([string]$Msg) Write-Host ('[OK] ' + $Msg) -ForegroundColor Green }
function Write-Warn { param([string]$Msg) Write-Host ('[!]  ' + $Msg) -ForegroundColor Yellow }
function Read-Value {
  param([string]$Prompt, [string]$Default = '', [switch]$Required)
  $tip = if ($Default) { "$Prompt [默认: $Default]" } else { $Prompt }
  $v = Read-Host $tip
  while ([string]::IsNullOrWhiteSpace($v)) {
    if ($Required) { Write-Warn '此项必填'; $v = Read-Host $tip }
    else { $v = $Default; break }
  }
  return $v.Trim()
}
function Esc([string]$S) {
  if ($null -eq $S) { return '' }
  $S = $S.Replace('\','\\').Replace('"','\"').Replace("`r",'\r').Replace("`n",'\n').Replace("`t",'\t')
  return $S
}

Write-Host ''
Write-Host '=== Harness Kit 初始化 ===' -ForegroundColor Cyan
Write-Host '填写配置，回车用默认值。'
Write-Host ''

$owner      = Read-Value -Prompt 'GitHub 用户名' -Required
$giteeOwner = Read-Value -Prompt 'Gitee 用户名（可留空）'
$hubRepo    = Read-Value -Prompt '中枢仓库名' -Default 'my-harness'
$userName   = Read-Value -Prompt 'Git 提交身份名'
$userEmail  = Read-Value -Prompt 'Git 提交邮箱'
$drive      = [System.IO.Path]::GetPathRoot((Get-Location).Path)
$defRoot    = $drive.TrimEnd([char]92) + [string][char]92 + 'projects'
$projectsRoot = Read-Value -Prompt '项目默认根目录' -Default $defRoot
$consolePort  = Read-Value -Prompt '控制台端口' -Default '4788'
$githubProxy  = Read-Value -Prompt 'GitHub 代理（可留空）'
$rawTools     = Read-Value -Prompt 'AI 入口文件(CODEBUDDY/AGENTS/CLAUDE,逗号分隔;空=全选)'

$allowed = @('CODEBUDDY','AGENTS','CLAUDE')
$picked = @()
if ([string]::IsNullOrWhiteSpace($rawTools)) { $picked = @('CODEBUDDY','AGENTS','CLAUDE') }
else {
  foreach ($part in ($rawTools -split '[,，;；\s]+')) {
    $t = $part.Trim().ToUpperInvariant()
    if ($t -and ($allowed -contains $t) -and ($picked -notcontains $t)) { $picked += $t }
  }
  if ($picked.Count -eq 0) { $picked = @('CODEBUDDY','AGENTS','CLAUDE') }
}
$aiTools = $picked
$entryNames = @(); foreach ($t in $aiTools) { $entryNames += ($t + '.md') }
$aiEntryFiles = $entryNames -join ' '
$root = $PSScriptRoot
if (-not $root) { $root = (Get-Location).Path }

# ---------- 1) config.json ----------
$toolsJson = '[' + (($aiTools | ForEach-Object { '"' + (Esc $_) + '"' }) -join ', ') + ']'
$lines = @(
  '{'
  '  "owner": "' + (Esc $owner) + '",'
  '  "gitee_owner": "' + (Esc $giteeOwner) + '",'
  '  "hub_repo": "' + (Esc $hubRepo) + '",'
  '  "user_name": "' + (Esc $userName) + '",'
  '  "user_email": "' + (Esc $userEmail) + '",'
  '  "projects_root": "' + (Esc $projectsRoot) + '",'
  '  "console_port": "' + (Esc $consolePort) + '",'
  '  "github_proxy": "' + (Esc $githubProxy) + '",'
  '  "ai_tools": ' + $toolsJson
  '}'
)
$noBom = New-Object System.Text.UTF8Encoding $false
[System.IO.File]::WriteAllText((Join-Path $root 'config.json'), ($lines -join "`n"), $noBom)
Write-Ok 'config.json 已生成'

# ---------- 2) 替换占位符 ----------
$exts = @('.md','.ps1','.js','.html','.css','.bat')
$jsRoot = $projectsRoot.Replace('\','\\')
$map = @{
  '{{OWNER}}'          = $owner
  '{{GITEE_OWNER}}'    = $giteeOwner
  '{{HUB_REPO}}'       = $hubRepo
  '{{USER_NAME}}'      = $userName
  '{{USER_EMAIL}}'     = $userEmail
  '{{CONSOLE_PORT}}'   = $consolePort
  '{{GITHUB_PROXY}}'   = $githubProxy
  '{{AI_ENTRY_FILES}}' = $aiEntryFiles
  '{{YEAR}}'           = (Get-Date).Year.ToString()
}
$changed = 0
Get-ChildItem -LiteralPath $root -Recurse -File -Force | Where-Object {
  $_.FullName -notmatch '[\\/]\.git[\\/]' -and
  ($exts -contains $_.Extension.ToLowerInvariant()) -and
  ($_.Name -ine 'config.json') -and ($_.Name -ine 'init.ps1')
} | ForEach-Object {
  $f = $_.FullName
  $text = [System.IO.File]::ReadAllText($f, [System.Text.Encoding]::UTF8)
  $orig = $text
  foreach ($k in $map.Keys) { $text = $text.Replace($k, $map[$k]) }
  if ($_.Extension.ToLowerInvariant() -eq '.js') { $text = $text.Replace('{{PROJECTS_ROOT}}', $jsRoot) }
  else { $text = $text.Replace('{{PROJECTS_ROOT}}', $projectsRoot) }
  if ($text -ne $orig) {
    $enc = if ($_.Extension.ToLowerInvariant() -eq '.ps1') { New-Object System.Text.UTF8Encoding $true } else { $noBom }
    [System.IO.File]::WriteAllText($f, $text, $enc)
    $changed++
  }
}
Write-Ok "占位符替换完成：$changed 个文件"

# ---------- 3) 收尾 ----------
Write-Host ''
Write-Host '=== 后续步骤 ===' -ForegroundColor Cyan
Write-Warn '确认无误后删除 init.ps1；把目录改名；关联到你自己的 GitHub 仓库并 push。'
Write-Host '  git remote add origin <你的仓库地址>'
Write-Host '  git add -A && git commit -m "init: apply config" && git push -u origin main'
Write-Ok '初始化完成。'
