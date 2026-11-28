# AGENTS.md — code level / уровень кода

Rules for any AI agent working in this repository. This file adds to the space and
project rules above it and never weakens them.
Правила для любого ИИ-агента в этом репозитории. Дополняют правила пространства и
проекта выше и не ослабляют их.

## What this repository is / Что это
A public template of a five-level rule structure for AI coding agents:
`starter/` (files to install), `docs/index.html` (the explainer page), `README*.md`.
Project documents, data and the risk register live outside this repository.

## Rules / Правила
1. **Nothing personal.** No real names, e-mail addresses, home paths (`/Users/…`, `/home/…`),
   session IDs, private repository or project names. Examples use `~`, `<ID>`, `13.16`,
   `MySpace`. Before every push run `bash tests/privacy-scan.sh`.
2. **Shell portability.** `bash` 3.2+ (macOS default) and Linux. Find tools with
   `command -v`; no hard-coded `/usr/bin/jq`. No BSD/GNU-only flags without a fallback
   (`stat`, `sed -i`, `date`, `realpath`).
3. **One place per setting.** Protected paths, the project ID pattern and the language
   live only in `starter/hooks/rules-paths.sh`.
4. **Roles by neutral keys** — `global-master`, `space-master`, `project-master`; labels
   in Russian and English.
5. **Claims about Claude Code** carry the version and date of the last probe. Unchecked
   behaviour is marked as an estimate or removed.
6. **Tests.** Any change in `starter/hooks/` or `starter/bin/` runs `bash tests/run.sh`;
   all must pass. CI runs the same on `pull_request` only.
7. **Nothing is deleted by an agent.** Tests clean only the temporary folders they create.
8. **No promises.** No "guaranteed", no time claims without a measurement.
