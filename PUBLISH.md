# PUBLISH.md —— 从零到发布：Harness Kit 式项目的完整流程

> 这份清单来自本项目一次真实发布（Windows + GitHub + Gitee + GitHub Actions）踩过的全部坑。
> 下次做新项目，从上往下照着走即可，不必重新试错。

---

## 阶段 0 · 动手前想清楚

- [ ] **定位一句话**：这个项目解决谁的什么痛点？（写不出来就先别写代码）
- [ ] **确认手上工具**：`git --version`、`gh --version`、`node -v`
- [ ] **决定可见性**：公开 / 私有；是否要做成模板仓库
- [ ] **确认无敏感信息**：项目里不该有令牌、真实姓名、内网路径

工作目录建议：`<你的工作盘>:\<项目名>`（与业务项目分开，别混在业务代码里）。

---

## 阶段 1 · 在本地把东西做对

### 1.1 编码铁律（PowerShell 项目必看）

| 文件类型 | 编码要求 | 原因 |
|---|---|---|
| `.ps1` | UTF-8 **带 BOM**（`EF BB BF`） | PS 5.1 无 BOM 会把中文读成乱码 |
| `.bat` | UTF-8 **无 BOM** + 首行 `chcp 65001` | 有 BOM 时 `@echo off` 会失效，cmd 报错 |
| `.md` / `.js` / `.json` | UTF-8 无 BOM | 通用约定 |
| `.yml` | UTF-8 无 BOM | Actions 解析要求 |

转换示例（PowerShell）：

```powershell
$f = '<你的工作盘>:\proj\x.ps1'
$t = [System.IO.File]::ReadAllText($f, [System.Text.Encoding]::UTF8)
[System.IO.File]::WriteAllText($f, $t, (New-Object System.Text.UTF8Encoding $true))   # $true = 带 BOM
# 无 BOM 用 $false
```

### 1.2 语法自检（不跑也能查）

```powershell
# PowerShell
$e = $null; $t = $null
[System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$t, [ref]$e) | Out-Null
if ($e.Count) { $e | ForEach-Object { "L$($_.Extent.StartLineNumber): $($_.Message)" } }

# Node.js
node --check script.js
```

> 别信“我写完了应该没问题”——本次就是靠 ParseFile 抓出了 6 个语法错误。

### 1.3 执行策略

用户机器常是 Restricted，脚本调用统一写成：

```bat
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0xxx.ps1"
```

`.ps1` 内部若用 `& $git ...` 调外部程序，注意 `$ErrorActionPreference` 要设 `Continue`——git/gh 的进度信息走 stderr，`Stop` 模式下会被当成致命错误中断。

### 1.4 参数传空格的坑（PowerShell 调外部程序）

```powershell
# ✗ 错误：参数被拆成多个
& $gh repo create harness-kit --description "AI harness scaffold"

# ✓ 正确：用 = 形式
& $gh repo create harness-kit '--description=AI-harness-scaffold'

# ✓ 或参数数组
$args = @('repo','create','harness-kit','--public')
& $gh @args
```

---

## 阶段 2 · 避免个人化信息泄漏到公开仓库

### 2.1 占位符策略

模板里**只留占位符**，用户跑一次初始化脚本替换成自己的值：

```
{{OWNER}}  {{HUB_REPO}}  {{USER_NAME}}  {{PROJECTS_ROOT}}  {{CONSOLE_PORT}}  {{YEAR}}
```

初始化脚本要点：
- 全部替换 `String.Replace()`，不用正则（避免 `$` 被解释）
- **`.js` 文件里的 Windows 路径要转义成双反斜杠**，其它文件用单反斜杠
- 写回时按扩展名区分 BOM（`.ps1` 带、其它不带）
- 替换完自动删掉用户没选中的可选模块

### 2.2 发布前脱敏审计（必做）

```powershell
$kit = '<你的工作盘>:\<项目>'
$pat = '你的用户名|你的邮箱|你的真实账号|D:\\你的路径|令牌片段|真实姓名'
Get-ChildItem $kit -Recurse -File |
  Where-Object { $_.Extension -in '.md','.ps1','.js','.json','.bat','.yml' } |
  Select-String -Pattern $pat -EA SilentlyContinue
```

要求 **0 命中**。

同时反向检查：**该保留的占位符还在**（别替换过头把文档里的 `{{OWNER}}` 也吃掉）。

### 2.3 `.gitignore` 先行

至少包含：`.env`、`.env.local`、`*.log`、`node_modules/`、`dist/`、`target/`、`__pycache__/`、`.venv/`、`*.bak`、`.idea/`、`.vscode/`

---

## 阶段 3 · 本地端到端实测（发布前）

不要直接推上去试。做法：**复制一份到临时目录，喂配置跑一遍**。

```powershell
$src = '<你的工作盘>:\<项目>'
$test = '<你的工作盘>:\tmp\<项目>-test'
Remove-Item $test -Recurse -Force -EA SilentlyContinue
Copy-Item $src $test -Recurse -Force

# 非交互喂输入（Read-Host 逐行读）
$input = "testuser`n`nmy-repo`nTest User`ntest@example.com`nE:\proj`n4999`n`n`n"
$input | powershell -NoProfile -ExecutionPolicy Bypass -File "$test\init.ps1"
```

检查清单：
- [ ] 生成的配置文件正确（尤其路径的 `\\` 转义）
- [ ] 替换后**无残留占位符**（除了脚本自身的映射表、和运行时占位符）
- [ ] `.ps1` 替换后仍带 BOM
- [ ] 替换后的脚本语法仍通过
- [ ] 服务能真正启动、API 能返回数据
- [ ] 临时目录用完删掉

---

## 阶段 4 · 发布到 GitHub

### 4.1 建仓

```powershell
$env:Path = "C:\Program Files\GitHub CLI;C:\Program Files\Git\cmd;" + $env:Path
$env:HTTPS_PROXY = 'http://127.0.0.1:7897'    # 需要代理才加

gh repo create <repo> --public
```

> `gh repo create` **只能用一个位置参数**（仓库名）。多加一个就报 `accepts at most 1 arg(s)`。

### 4.2 推送

```powershell
git init -b main
git config user.name "你的名字"; git config user.email "你的邮箱"
git add -A
git commit -m "init: v1"
git remote add origin https://github.com/<owner>/<repo>.git
git push -u origin main
```

### 4.3 设为模板仓库（关键坑）

`gh repo create` **没有** `--template` 用来“设为本仓库为模板”的选项。
`-p/--template <repo>` 是“基于某模板创建”，完全不是一回事。

正确做法：建完之后用 API 打补丁：

```powershell
gh api --method PATCH repos/<owner>/<repo> -f is_template=true
```

验证：

```powershell
$r = gh api repos/<owner>/<repo> | ConvertFrom-Json
"private=$($r.private) is_template=$($r.is_template)"
```

---

## 阶段 5 · 发布到 Gitee（国内镜像）

### 5.1 建仓

Gitee API v5 的令牌是 **query 参数**，不是 header：

```powershell
$tok = '<你的令牌>'
$body = @{ name='<repo>'; description='...'; private=$false; auto_init=$false } | ConvertTo-Json
Invoke-RestMethod -Uri "https://gitee.com/api/v5/user/repos?access_token=$tok" `
  -Method Post -Body $body -ContentType 'application/json'
```

> 坑：即使传 `private=false`，返回可能是 `private=True`。**别用 API 改公开性**，PATCH 会报 400。去网页改：仓库设置 → 基本信息 → 是否开源 → 保存（见 5.3）。

### 5.2 推送（认证坑）

Gitee 已禁用账号密码推送。必须用私人令牌，且**用户名固定是 `oauth2`**：

```powershell
git remote add gitee https://gitee.com/<gitee用户名>/<repo>.git
git push gitee main
```

令牌存本机凭证（不进仓库）：

```powershell
git config --global credential.helper store
# 文件：$env:USERPROFILE\.git-credentials，内容一行：
# https://oauth2:<令牌>@gitee.com
```

令牌权限勾选 `projects` 即可。

### 5.3 网页改公开（API 改不了）

1. 打开 `https://gitee.com/<用户名>/<仓库>/settings`
2. 「基本信息」→「是否开源」→ 选 **开源（所有人可见）**
3. 点保存 → 出现「更新成功！」

**真正验证公开**（这条最重要，不能只看设置页）：

```powershell
# 不带令牌匿名访问
Invoke-RestMethod -Uri "https://gitee.com/api/v5/repos/<用户名>/<仓库>"
# 必须返回 private=False
```

---

## 阶段 6 · GitHub Actions 自动同步 Gitee

### 6.1 配置 secrets

```powershell
gh secret set GITEE_TOKEN --repo <owner>/<repo>       # 从 stdin 读值
gh secret set GITEE_USERNAME --repo <owner>/<repo>
gh secret list --repo <owner>/<repo>
```

### 6.2 workflow 写法（已踩坑修正）

```yaml
- name: Mirror to Gitee
  if: steps.check.outputs.ready == 'true'
  env:
    GITEE_USERNAME: ${{ secrets.GITEE_USERNAME }}
    GITEE_TOKEN: ${{ secrets.GITEE_TOKEN }}
    REPO: ${{ github.event.repository.name }}
  run: |
    set -e
    URL="https://oauth2:${GITEE_TOKEN}@gitee.com/${GITEE_USERNAME}/${REPO}.git"
    curl -s -X POST "https://gitee.com/api/v5/user/repos?access_token=${GITEE_TOKEN}" \
      -H "Content-Type: application/json" \
      -d "{\"name\":\"${REPO}\",\"private\":false,\"auto_init\":false}" || true
    git remote add gitee "$URL" 2>/dev/null || git remote set-url gitee "$URL"
    git push gitee "HEAD:refs/heads/main" --force
```

**两个关键坑**：
1. **不要用 `git push --mirror`** —— 会把 `refs/remotes/origin/*` 这类隐藏引用一起推，Gitee 报
   `remote rejected origin/main -> origin/main (deny updating a hidden ref)`。
2. **secrets 未配置时要能优雅跳过**，别让模板使用者看到失败的红叉。

### 6.3 验证

```powershell
gh workflow run sync-to-gitee.yml --repo <owner>/<repo>
gh run list --repo <owner>/<repo> --workflow sync-to-gitee.yml --limit 2
# 确认 completed success

# 确认 Gitee 收到同一个 commit
Invoke-RestMethod -Uri "https://gitee.com/api/v5/repos/<用户名>/<仓库>/branches/main?access_token=$tok"
```

---

## 阶段 7 · 文档收尾

- [ ] `README.md`（中文）+ `README_EN.md`（英文），顶部互相链接
- [ ] badge：License / Platform / CI 状态
- [ ] 快速开始 3 步（能不懂技术也照做）
- [ ] **占位符清单表**（用户改配置时最需要）
- [ ] FAQ 收进所有踩过的坑
- [ ] `LICENSE`（MIT 就够，版权行用 `{{YEAR}}` 占位）
- [ ] 明确说明“重新跑初始化会覆盖手改内容”

---

## 阶段 8 · 发布后自检

```powershell
# GitHub
$g = gh api repos/<owner>/<repo> | ConvertFrom-Json
"private=$($g.private) template=$($g.is_template) branch=$($g.default_branch)"

# Gitee 匿名可读
Invoke-RestMethod -Uri "https://gitee.com/api/v5/repos/<用户名>/<仓库>" | Select private

# 两端 commit 一致
```

- [ ] GitHub 公开 + 模板标记生效
- [ ] Gitee 公开 + 匿名可读
- [ ] 两端 commit hash 相同
- [ ] Actions 最近一次 success
- [ ] 无敏感信息（再跑一次 2.2 的审计）

---

## 附：本次踩坑速查

| 现象 | 原因 | 解决 |
|---|---|---|
| PS 中文乱码 | `.ps1` 无 BOM | 存成 UTF-8 with BOM |
| `.bat` 首句报错 | 有 BOM | 存成 UTF-8 无 BOM |
| 脚本报语法错但看着没问题 | 编码错位连累解析 | `ParseFile` 自检定位行号 |
| `gh repo create` 报 `accepts at most 1 arg(s)` | 位置参数多了 / 带空格参数被拆 | 只用 1 个位置参数，`--opt=value` 形式 |
| `--template` 没能设成模板仓库 | 该参数是“基于模板创建” | `gh api PATCH` + `is_template=true` |
| Gitee PATCH 改公开返回 400 | Gitee API 限制 | 网页设置页改 |
| `git push gitee` 报密码错误 | 用户名填了账号名 | 用户名必须是 `oauth2` |
| Actions 推 Gitee 报 hidden ref | 用了 `--mirror` | 改 `push HEAD:refs/heads/main` |
| `git` 报 `dubious ownership` | 目录属主不符 | `git config --global --add safe.directory <路径>` |
| GitHub 连接被重置 | 需要代理 | `http.proxy = http://127.0.0.1:7897` |
