# CLAUDE.md — 项目入口（Claude Code 读这个）

> Claude Code 会自动加载本文件作为项目指令。接手前按下面流程做，方便其它 AI 接着干。

## Before you start (every session)
1. Run `git pull` first — pick up the latest handoff card another AI (DSH/WorkBuddy) just wrote.
2. Read `HANDOFF.md`: current status, next steps, last-updated-by.
3. Read `README.md` for what this project is.
4. When in doubt, ask the human — do not invent project background.

## Three iron rules
1. **Human decides**: direction, trade-offs, publishing, spending — propose, let the human decide.
2. **Persist locally**: write context into `HANDOFF.md`, never lock it in a chat session.
3. **Tool-agnostic**: switching AI = swapping a reader. Same files, seamless handoff.

## Before you finish (the key to seamless switching)
1. Update `HANDOFF.md`: status, next steps, "last updated" time, "last updated by = Claude", append a handoff-log row.
2. `git add -A` → `git commit -m "..."` → `git push`.
3. Then DSH / WorkBuddy / Codex can open the same folder and continue.

## Hub
- Global rules live in `{{HUB_REPO}}`. Default projects root: `{{PROJECTS_ROOT}}`.
