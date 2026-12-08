# CODEBUDDY.md — 项目入口（WorkBuddy / CodeBuddy 读这个）

> WorkBuddy 会自动把本文件注入项目上下文。接手前按下面流程做，方便其它 AI 接着干。

## 开工前（每次必做）
1. 先 `git pull` —— 拿到别人（可能是 DSH/Claude）刚写的最新交接卡。
2. 读 `HANDOFF.md`：看"当前状态""下一步待办""最后更新的 AI"。
3. 读 `README.md` 了解项目本身。
4. 有疑问先问人，不要脑补背景。

## 三条铁律
1. **决策权留给人**：方向、取舍、对外发布、花钱，先给方案让人拍板。
2. **本地沉淀**：上下文写进 `HANDOFF.md`，不锁在会话里。
3. **工具无关**：换 AI = 换读取者，读同一批文件就能接手。

## 收尾（无缝切换的关键，每次必做）
1. 在 `HANDOFF.md` 更新：当前状态、下一步、"最后更新"时间、"最后更新的 AI = WorkBuddy"，交接日志倒序追加一行。
2. `git add -A` → `git commit -m "..."` → `git push`。
3. 这样切到 DSH / Claude / Codex 打开同一目录就能接着干。

## 中枢
- 全局规矩在 `{{HUB_REPO}}`。项目默认根目录：`{{PROJECTS_ROOT}}`。
- 若用 WorkBuddy：真正生效的全局记忆是 `~/.workbuddy/user-<你的ID>-personal/MEMORY.md`，把"开工读 HANDOFF、收尾写回并 push"的指针写进去。
