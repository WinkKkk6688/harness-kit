# Harness Kit

[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/platform-Windows-blue.svg)](https://github.com/{{OWNER}}/{{HUB_REPO}})
[![Sync to Gitee](https://github.com/{{OWNER}}/{{HUB_REPO}}/actions/workflows/sync-to-gitee.yml/badge.svg)](https://github.com/{{OWNER}}/{{HUB_REPO}}/actions/workflows/sync-to-gitee.yml)

**中文** | [English](README_EN.md)

**让多个 AI 无缝切换、共享同一个项目的脚手架。**

用 Claude、CodeBuddy/WorkBuddy、DSH、Codex、Cursor 做项目，最痛的是——换一个工具就要重新交代一遍背景。Harness Kit 让所有 AI 读写同一批 Markdown 文件，上下文存在本地 + git，和具体 AI 平台彻底解耦。换 AI、换电脑，打开目录就能接着干。

## 核心理念 · 三条铁律

1. **决策权留给人** —— 方向、取舍、发布、花钱，AI 先给方案，人拍板。
2. **本地沉淀** —— 上下文写进文件，不锁在任何 AI 的会话里。
3. **工具无关** —— 换 AI = 换一个读取者。读同一批文件就能接手，不用重新教。

## 工作原理

**Hub-and-Spoke 结构**：
- 一个**中枢仓库** `{{HUB_REPO}}`：只放 `.md` 规矩、台账、模板，不放业务代码。
- 每个项目一个**私有仓库** `proj-<项目名>`，代码 + 交接卡在一起。

**三件套入口 + 交接卡**（每个项目目录都有）：
| 文件 | 谁读 |
|---|---|
| `CODEBUDDY.md` | WorkBuddy / CodeBuddy |
| `AGENTS.md` | DSH / Codex / Cursor |
| `CLAUDE.md` | Claude Code |
| `HANDOFF.md` | **所有 AI 共读共写** —— 状态、下一步、交接日志 |

**节奏**：开工先 `git pull` → 读 `HANDOFF.md`；收尾写回 `HANDOFF.md` → `git add/commit/push`。下一个 AI 打开同一目录就能接着干。

## 快速开始（3 步）

1. 在 GitHub 点 **Use this template** 用本仓库创建你的私有中枢仓库。
2. clone 下来，双击 `init.ps1`，填你的账号、路径、端口、要用哪些 AI（不用记命令）。
3. 双击 `console\启动控制台.bat`，浏览器打开控制台，开始用。

初始化会自动把所有占位符替换成你的值，生成你的专属版本。

## 目录结构

```
{{HUB_REPO}}/
├─ init.ps1              # 第一次运行的配置向导
├─ config.json           # 你的配置（init 生成）
├─ new-project.ps1       # 新建/接入项目（三件套+脱敏+建仓+推送）
├─ sync.ps1              # 双远端同步（GitHub + Gitee）
├─ REPO-REGISTRY.md      # 项目台账：项目名 ↔ 仓库 ↔ 真实目录
├─ AGENTS.md             # 中枢总规矩（所有 AI 入口）
├─ templates/            # 拷到每个项目的入口模板
│  ├─ AGENTS.md / CODEBUDDY.md / CLAUDE.md / HANDOFF.md
├─ console/              # 本地网页控制台（零依赖 Node）
│  ├─ 启动控制台.bat / server.js / index.html / style.css / app.js
└─ installer/            # 换电脑一键安装器
```

## 日常工作流

| 场景 | 操作 |
|---|---|
| 开工 | `git pull` → 读 `HANDOFF.md` 的下一步 |
| 收尾 | 写回 `HANDOFF.md`（状态/下一步/谁改的）→ 双击 `同步.bat` 或跑 `sync.ps1` |
| 新建项目 | `new-project.ps1 -Name "xxx" -Desc "描述"` |
| 接入已有目录 | `new-project.ps1 -Name "xxx" -Path "真实目录" -Desc "描述"` |
| 换 AI 接手 | 打开项目目录 → 读入口文件 + `HANDOFF.md` → 开工 |
| 换电脑 | 拷 `installer/` 过去双击 → 填令牌 → clone 中枢 |

## 配置说明（config.json）

| 字段 | 含义 |
|---|---|
| `owner` | GitHub 用户名 |
| `gitee_owner` | Gitee 用户名（空则只用 GitHub） |
| `hub_repo` | 中枢仓库名 |
| `user_name` / `user_email` | git 提交身份 |
| `projects_root` | 新项目默认根目录 |
| `console_port` | 控制台端口（默认 4788） |
| `github_proxy` | GitHub 代理（可空） |
| `ai_tools` | 要生成的入口文件：CODEBUDDY / AGENTS / CLAUDE |

## 占位符清单

模板仓库里的文件用 `{{XXX}}` 占位。`init.ps1` 跑完后会把它们全部替换成你的值，**替换是原地覆盖**，所以：

- 想改配置，重新跑 `init.ps1` 即可（会重新询问并覆盖）。
- 已经初始化过的仓库不要再跑一次，否则会覆盖你手改的内容——需要改就直接编辑 `config.json` 和相应文件。

| 占位符 | 替换为 | 出现位置 |
|---|---|---|
| `{{OWNER}}` | GitHub 用户名 | README、LICENSE、installer |
| `{{GITEE_OWNER}}` | Gitee 用户名 | installer |
| `{{HUB_REPO}}` | 中枢仓库名 | README、AGENTS.md |
| `{{USER_NAME}}` | git 提交身份名 | AGENTS.md、installer |
| `{{USER_EMAIL}}` | git 提交邮箱 | installer |
| `{{PROJECTS_ROOT}}` | 项目默认根目录 | AGENTS.md、模板（JSON 文件内自动转双反斜杠） |
| `{{CONSOLE_PORT}}` | 控制台端口 | 启动控制台.bat |
| `{{GITHUB_PROXY}}` | GitHub 代理 | 按需 |
| `{{AI_ENTRY_FILES}}` | 选中的入口文件名列表 | 按需 |
| `{{YEAR}}` | 当前年份（自动） | LICENSE 版权行的年份 |

`new-project.ps1` 里另有 `{{NAME}}` / `{{DESC}}` / `{{REPO_NAME}}`，那是**运行时**占位符（新建项目时用参数填），不用手动改。

## 想做一个自己的类似项目？

看 [PUBLISH.md](PUBLISH.md) —— 从零到发布的完整清单，含编码铁律、脱敏审计、模板仓库设置、Gitee 镜像、Actions 自动同步，以及本项目踩过的全部坑的速查表。

## 常见问题

- **PowerShell 脚本中文乱码 / 跑不起来**：`.ps1` 必须存成 UTF-8 **带 BOM**；`.bat` 必须 UTF-8 **无 BOM** 且首行 `chcp 65001`；执行策略受限时用 `powershell -ExecutionPolicy Bypass -File xxx.ps1`。
- **WorkBuddy 读不到全局指针**：它有两份 `MEMORY.md`，真正生效的是 `~/.workbuddy/user-<你的ID>-personal/MEMORY.md`，不是 `~/.workbuddy/MEMORY.md`。
- **Gitee 推送报密码错**：Gitee 已禁用账号密码推送，要用私人令牌，**用户名固定填 `oauth2`**，令牌存本机 `~/.git-credentials`，别写进仓库。
- **同一个文件两个 AI 同时改**：约定同一时间只有一个 AI 写，靠 `HANDOFF.md` 的交接日志协调。

## License

MIT © {{OWNER}}
