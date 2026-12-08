# 一键安装.ps1 — 换电脑装好 Harness Kit（配置由 init.ps1 写入占位符）
# 由 一键安装.bat 调用（绕过执行策略）。所有路径动态生成，不写死。

$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8

function Say($m,$c="White"){ Write-Host $m -ForegroundColor $c }
function Ok($m){ Say "  [OK] $m" "Green" }
function Warn($m){ Say "  [!] $m" "Yellow" }
function Err($m){ Say "  [X] $m" "Red" }
function Head($m){ Say "`n========== $m ==========" "Cyan" }
function Find-Tool($names){ foreach($n in $names){ $c=Get-Command $n -EA SilentlyContinue; if($c){return $c.Source} }; return $null }

# 这些占位符由 init.ps1 按用户配置替换
$owner   = "{{OWNER}}"
$gitee   = "{{GITEE_OWNER}}"
$hubRepo = "{{HUB_REPO}}"
$port    = "{{CONSOLE_PORT}}"
$repoGH  = "https://github.com/$owner/$hubRepo.git"
$repoGT  = if($gitee){ "https://gitee.com/$gitee/$hubRepo.git" } else { "" }

Head "Harness Kit 跨电脑一键安装器"

# 1) 工具
Head "第 1 步：检测工具（git / GitHub CLI / Node.js）"
$git = Find-Tool @('git'); if(-not $git){ $p="C:\Program Files\Git\cmd\git.exe"; if(Test-Path $p){$git=$p} }
$gh  = Find-Tool @('gh');  if(-not $gh){  $p="C:\Program Files\GitHub CLI\gh.exe"; if(Test-Path $p){$gh=$p} }
$node= Find-Tool @('node')
function Install-Bin($id,$label){ Warn "$label 未安装，尝试 winget 安装..."; try{ & winget install --id $id -e --silent --accept-package-agreements --accept-source-agreements 2>&1|Out-Null; if($LASTEXITCODE -eq 0){Ok "$label 安装成功";return $true} }catch{}; return $false }
if(-not $git){ $null=Install-Bin 'Git.Git' 'Git'; $git=Find-Tool @('git'); if(-not $git){$p="C:\Program Files\Git\cmd\git.exe";if(Test-Path $p){$git=$p}} }
if(-not $gh){ $null=Install-Bin 'GitHub.cli' 'GitHub CLI'; $gh=Find-Tool @('gh'); if(-not $gh){$p="C:\Program Files\GitHub CLI\gh.exe";if(Test-Path $p){$gh=$p}} }
if(-not $node){ $null=Install-Bin 'OpenJS.NodeJS.LTS' 'Node.js'; $node=Find-Tool @('node') }
$miss=@(); if(-not $git){$miss+='Git'}; if(-not $gh){$miss+='GitHub CLI'}; if(-not $node){$miss+='Node.js'}
if($miss.Count -gt 0){ Err "工具未就绪：$($miss -join '、')"; Say "手动装后重跑：git-scm.com / cli.github.com / nodejs.org" "Yellow"; Read-Host "回车退出"; exit 1 }
Ok "工具链齐全"

# 2) 目录
Head "第 2 步：选安装目录"
$def="D:\$hubRepo"
$dir=Read-Host "中枢安装目录（直接回车用默认：$def）"; if(-not $dir){$dir=$def}
if(Test-Path "$dir\AGENTS.md"){ Warn "目录已有内容"; $a=Read-Host "输入 Y 覆盖更新，其它退出"; if($a -notmatch '^[Yy]'){exit 0} }
Ok "目录：$dir"

# 3) 登录 GitHub
Head "第 3 步：GitHub 登录（私有仓库必需）"
$logged=$false
if($gh){ $st=& $gh auth status 2>&1|Out-String; if($st -match 'Logged in to'){$logged=$true;Ok "已登录 GitHub"} }
if(-not $logged){ Warn "即将打开浏览器授权"; & $gh auth login --web --git-protocol https --scopes "repo" 2>&1|Out-Null; $st2=& $gh auth status 2>&1|Out-String; if($st2 -match 'Logged in to'){$logged=$true;Ok "登录成功"}else{Err "登录未完成";Read-Host "回车退出";exit 1} }

# 4) clone（优先 Gitee 国内）
Head "第 4 步：下载中枢仓库"
$parent=Split-Path $dir -Parent; if(-not (Test-Path $parent)){New-Item -ItemType Directory -Path $parent -Force|Out-Null}
if(Test-Path "$dir\.git"){ Ok "已存在，git pull"; & $git -C $dir pull 2>&1|Out-Null }
else{
  Say "1 = Gitee（国内快）  2 = GitHub" "Cyan"; $s=Read-Host "选源（默认 1）"
  $order = if($s -eq '2'){@($repoGH,$repoGT)}else{@($repoGT,$repoGH)}
  foreach($u in $order){ if(-not $u){continue}; Warn "clone $u"; & $git clone $u $dir 2>&1|Out-Null; if(Test-Path "$dir\AGENTS.md"){Ok "clone 成功";break} }
  if(-not (Test-Path "$dir\AGENTS.md")){ Err "clone 失败，检查网络/登录/代理"; Read-Host "回车退出"; exit 1 }
}
& $git -C $dir config user.name "{{USER_NAME}}" 2>&1|Out-Null
& $git -C $dir config user.email "{{USER_EMAIL}}" 2>&1|Out-Null

# 5) 生成脚本（动态路径）
Head "第 5 步：生成启动脚本"
$consoleDir=Join-Path $dir "console"
$bat=@"
@echo off
chcp 65001 >nul
cd /d "$consoleDir"
echo Starting Harness Kit Console...
start "" http://127.0.0.1:$port/
"$node" server.js
pause
"@
[System.IO.File]::WriteAllText((Join-Path $consoleDir "启动控制台.bat"),$bat,(New-Object System.Text.UTF8Encoding $false))
Ok "启动控制台.bat 已生成"

# 6) Gitee 令牌（可选）
Head "第 6 步：Gitee 令牌（可选，国内加速/备份）"
if($gitee){
  Say "获取：gitee.com → 设置 → 私人令牌 → 生成（勾 projects）" "Yellow"
  $tok=Read-Host "Gitee 私人令牌（回车跳过）"
  if($tok){
    & $git config --global credential.helper store 2>&1|Out-Null
    $cf="$env:USERPROFILE\.git-credentials"; $old=@()
    if(Test-Path $cf){$old=Get-Content $cf -Encoding UTF8|Where-Object{$_ -notmatch 'gitee\.com'}}
    ($old+"https://oauth2:$tok@gitee.com")|Set-Content $cf -Encoding UTF8
    $rms=@(& $git -C $dir remote 2>$null); if($rms -notcontains 'gitee'){& $git -C $dir remote add gitee $repoGT 2>&1|Out-Null}
    Ok "Gitee 已配置"
  }
}

# 7) WorkBuddy 全局指针（可选）
Head "第 7 步：WorkBuddy 全局记忆指针（如果用 WorkBuddy）"
$wbp=Join-Path $env:USERPROFILE ".workbuddy\user-{{OWNER}}-personal\MEMORY.md"
$ds=Get-ChildItem (Join-Path $env:USERPROFILE ".workbuddy") -Directory -EA SilentlyContinue|Where-Object{$_.Name -like 'user-*-personal'}|Select-Object -First 1
if($ds){$wbp=Join-Path $ds.FullName "MEMORY.md"}
if(Test-Path $wbp){
  $cur=Get-Content $wbp -Raw -Encoding UTF8
  if($cur -notmatch 'Harness Kit'){
    $ptr="`n`n## Harness Kit 入口（安装器写入）`n- 中枢：$dir`n- 项目目录查 $dir\REPO-REGISTRY.md`n- 开工 git pull + 读 HANDOFF.md；收尾写回 HANDOFF.md 再 push`n"
    Add-Content -LiteralPath $wbp -Value $ptr -Encoding UTF8; Ok "已写入 WorkBuddy 记忆"
  } else { Ok "已有指针" }
} else { Warn "未检测到 WorkBuddy，跳过" }

Head "安装完成！"
Say "中枢：$dir" "Green"
Say "控制台：双击 $consoleDir\启动控制台.bat" "Green"
Say "同步：双击 $dir\同步.bat" "Green"
$a=Read-Host "现在启动控制台？(Y/N)"; if($a -match '^[Yy]'){ Start-Process -FilePath $node -ArgumentList "server.js" -WorkingDirectory $consoleDir -WindowStyle Hidden; Start-Sleep 2; Start-Process "http://127.0.0.1:$port/"; Ok "已启动" }
Say "换电脑完成，所有上下文都在 git 里。" "Cyan"
Read-Host "回车退出"
