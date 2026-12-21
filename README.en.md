# AI Workspace Blueprint — a rule structure for AI coding agents

[Русский](README.md) · [Explainer page](https://tskbo.github.io/13.16-ai-workspace-blueprint/) · MIT

A template for laying out rules for AI agents (Claude Code and others that read
`AGENTS.md`) across five levels, so that every rule has one place, every level has
one owner, and hooks — not only text — check that the rules are kept.

| Level | Metaphor | Rule file | Who changes it |
|---|---|---|---|
| Computer | company charter | `~/.claude/CLAUDE.md` | global-master |
| Space | building | `<space>/AGENTS.md` | global-master |
| Project | room | `<ID>/AGENTS.md` | global-master, space-master |
| Code | workshop | `<ID>/code/AGENTS.md` | + project-master |
| Session | employee on shift | the session's task | whoever sets the task |

## Project card

The repository follows its own rules: it is the `code/` folder of a project.

| Field | Value |
|---|---|
| ID | 13.16 |
| Name | ai-workspace-blueprint |
| Area | 10-19 projects |
| Category | 13 internal tools |
| Purpose | a public map and starter kit of the rule structure for AI (global → space → project → code → session) |
| Status | published (28.11.2026) |

Project documents (`docs/`: plan, decisions, risk register), data (`data/`) and
results (`output/`) live next to `code/` and are **not part of this repository**:
only code and templates are here.

## The 13 structure rules

1. Five levels, one rule file each.
2. An inner level adds or tightens, never weakens.
3. One content — one place.
4. Rules for every AI live in `AGENTS.md`; `GEMINI.md` and `QWEN.md` only point to it.
5. `CLAUDE.md` only globally: below, it (like `CLAUDE.local.md`) by default stops `AGENTS.md`
   being read up the folder chain.
6. One registry of spaces and roles — `~/.claude/roles.md`.
7. A permanent project number `NN.NN-name` (Johnny.Decimal by default).
8. Project skeleton `docs/ sources/ data/ code/ output/ archive/`, depth ≤ 6.
9. One master session per level; the senior one sets tasks and does not write the junior's rules.
10. Check the place in the first answer line; outside the registry — no work.
11. Rules are guarded by a mechanism (a hook), not by text alone.
12. Skills by level: global → space → project → session.
13. Nothing is deleted: move to the trash, a human deletes.

## What is inside

```
starter/
  global/CLAUDE.{ru,en}.md        structure rules for ~/.claude/CLAUDE.md
  registry/roles.md.tmpl          registry of spaces and roles (keys global-master, space-master)
  space/AGENTS.{ru,en}.md         space rules + GEMINI.md, QWEN.md (pointers)
  project/AGENTS.{ru,en}.md       project rules, roles.md.tmpl (project-master)
  project/code/AGENTS.{ru,en}.md  technical rules of the repository
  hooks/                          session-start, rules-guard, rules-watch, rules-lib, rules-paths
  bin/                            install.sh, doctor.sh, take-role.sh, new-project.sh,
                                  sandbox-rules.sh (optional OS-level ban)
  tests/hooks/                    hook tests
  settings.example.json           hook wiring
tests/                            run.sh, install-test.sh, sandbox-test.sh, privacy-scan.sh
docs/index.html                   explainer page (GitHub Pages)
```

All settings — protected paths, the project ID pattern, the message language — are
in one file, `starter/hooks/rules-paths.sh`.

## Apply in 5 steps

1. Install `bash`, `git`, `jq` and Claude Code.
2. `git clone https://github.com/tskbo/13.16-ai-workspace-blueprint && cd 13.16-ai-workspace-blueprint`
3. `bash starter/bin/install.sh --space MySpace --dir ~/MySpace --lang en` — the
   installer overwrites nothing: existing files are skipped and listed. If
   `~/.claude/settings.json` already existed, copy the `hooks` block from
   `starter/settings.example.json` into it yourself.
4. `bash ~/.claude/bin/doctor.sh` — expect `errors 0`.
5. Open Claude Code in `~/.claude`, then in `~/MySpace`; in your own terminal assign
   the roles: `bash ~/.claude/bin/take-role.sh global` and
   `bash ~/.claude/bin/take-role.sh space MySpace`. The first answer line of a new
   session shows the place and the role.

Measured 28.11.2026 (macOS, Claude Code 2.1.332): steps 3–4 by script — 9–10 seconds
of machine time; the first answer of a new session with the place line — 6–10 seconds.
Human time for all five steps has not been measured.

New project: `bash ~/.claude/bin/new-project.sh ~/MySpace/10-19-projects/12-tools/12.34-name`.

## OS-level ban (optional)

The hook sees a write through `python` or a script only after the command. The Claude Code
sandbox forbids it by means of macOS or Linux. It does not limit Edit and Write: those are
checked by `rules-guard`, so master sessions edit the rules with these tools.

- `bash ~/.claude/bin/sandbox-rules.sh` — show the setting, change nothing.
- `bash ~/.claude/bin/sandbox-rules.sh --apply` — turn it on; run by the owner in the
  owner's own terminal. Only the `sandbox` block of `~/.claude/settings.json` changes.
- To turn it off: `"enabled": false` in that block. `doctor.sh` shows whether every file is
  covered.

Probe of 21.12.2026 (macOS, Claude Code 2.1.332, terminal and app): direct writing, deleting
and replacing rule files by a command failed, also through a link. In the terminal, Edit by a
master session worked, Edit by a session without a role was denied by the hook. Commits work.

Before you turn it on:

- **The sandbox limits every command of Claude, not only the rules.** Commands can write to
  the working folder and a temporary one, new network hosts need permission, and `gh` on
  macOS may need an [exclusion](https://code.claude.com/docs/en/sandbox-setup).
- **Switching branches or merging when a rule file changes is dangerous.** Git switched the
  branch and reported success, but the file stayed old: the next `git commit -a` would have
  written the old rules over the new ones. Do this in your own terminal.
- **New projects are created by the owner in the owner's terminal.** On Linux the list holds
  exact paths; `new-project.sh` adds to it. On macOS new files are covered at once.
- **The ban can be bypassed.** In the probe a command moved the `code/` folder to a temporary
  one, changed the rule file there and moved the folder back. The sandbox let it through,
  `rules-watch` raised the alarm. So `rules-watch` stays on.
- **The space's `.git` folder is open for commits.** A command can commit another text of the
  rules without touching the file. `hooks`, `config`, `info` and `modules` in `.git` are closed.
- **It is not a security boundary** —
  [Anthropic](https://code.claude.com/docs/en/sandboxing) says so too. Claude can ask to
  rerun a command outside the sandbox, and auto mode may approve it. To forbid the rerun:
  `"allowUnsandboxedCommands": false`. Commands from `excludedCommands`, your commands after
  `!`, hooks and local MCP servers stay outside the sandbox too.
- **On Linux the ban has not been tested live.** It needs `bubblewrap` and `socat`: without
  them commands run without the sandbox unless you set `"failIfUnavailable": true`. A command
  can still create a new `AGENTS.md` or `CLAUDE.md` there; a project's new `roles.md` is closed
  in advance.

## Requirements and limits

- macOS (tested) or Linux (bash, git, jq). On Ubuntu the hook and installer checks passed
  in GitHub Actions on 21.12.2026; there has been no live Claude Code session on Linux.
  Windows has not been tested.
- bash 3.2 or newer; `jq` is found with `command -v`. Without `jq` the hooks deny
  rule-file edits.
- Claude Code: `AGENTS.md` is read directly since version 2.1.277, blocking on a hook
  failure (`onFailure`) works since 2.1.295 — per the documentation as of 21.12.2026.
  Tested on 2.1.332: levels 2–4 are read by the built-in `agents-md` plugin; the hooks and
  the global `CLAUDE.md` also work with a `CLAUDE_CONFIG_DIR` folder.
- The starter's hooks are wired into Claude Code only. They do not guard other agents.
- **Codex does not see every level by default.** It collects `AGENTS.md` from the Git root
  down to the current folder. `code/` is its own repository, so when started in `code/` it
  does not read the space and project rules, and it never reads `~/.claude/CLAUDE.md` (its
  global file is `~/.codex/AGENTS.md`). Rules are limited to 32 KiB by default. This is per
  the [OpenAI documentation](https://learn.chatgpt.com/docs/agent-configuration/agents-md)
  as of 21.12.2026, not tested live. For now, name the files Codex needs in the prompt.
- The hooks restrict Claude sessions, not the human: the owner edits any file.

## Weak points (as of 21.12.2026)

- **`rules-guard` checks the command text.** It denies an explicit write (`>`, `cp`,
  `mv`, `sed -i`, `git checkout` …) into a rule file. A write through `python`, a
  script or `$(…)` passes: `rules-watch` catches it after the command and reports it,
  but rolls nothing back. The sandbox can forbid such a write, see above.
- **A failure of the hook itself.** If `rules-guard` cannot start or takes longer than 10
  seconds, Claude Code lets the action through unless `settings.json` has
  `"onFailure": "block"`. The starter has that line since 21.12.2026: if you installed
  earlier, add it yourself. The flip side: with the hook file missing, every edit and
  command of Claude is blocked, and you repair it in your own terminal. Probe of 21.12.2026
  on 2.1.332 with the hook file missing: without the line the command ran, with it the command
  was blocked. A hanging hook has not been tested live.
- **`rules-watch` does not see everything.** It misses files outside git and outside
  the Claude config folder; a write by a background process after the command ends is
  attributed to the next command or missed. If a command moved into a repository that its
  text does not reveal (`cd $d`), writes there are noticed, deletions and commits are not.
  It does not see rule files in folders with a space in the name.
- **`CLAUDE.local.md` is not guarded.** It stops `AGENTS.md` from being read (rule 5), yet
  any session can create it: the hooks stay silent. `doctor.sh` shows it.
- **Someone else's simultaneous edit looks like yours.** If another session changes an
  uncommitted rule file while your command runs, `rules-watch` attributes the change to
  your command. We saw such a false alarm on 28.11.2026.
- **A role rests on the session id.** After `/clear` or a fork the id changes and the
  role must be assigned again. `take-role.sh` takes the newest session in the folder by
  log-file time: check the shown last message before confirming.
- **project-master is assigned by writing a row** into `<ID>/roles.md` by a senior
  session — no password. The system password is required only for global-master and
  space-master. If the project had no `roles.md` yet, a session that creates it by a
  script with its own id raises no alarm.
- **`take-role.sh` reads session logs** from `~/.claude/projects/<folder>/*.jsonl`. This
  is the internal layout of Claude Code 2.1.332 and may change in another version.
- **Rule 5 rests on Claude Code's behaviour.** Probe of 28.11.2026, version 2.1.332:
  `AGENTS.md` up the folder chain is read by the built-in `agents-md` plugin. Without a
  `CLAUDE.md` in the project, a session in `code/` saw the rules of all four levels.
  With a `CLAUDE.md` in the project folder only the global `CLAUDE.md` and that file
  remained: the space, project and code `AGENTS.md` dropped out. Repeat the probe after
  a Claude Code update. Per the [documentation](https://code.claude.com/docs/en/memory#agents-md)
  `CLAUDE.local.md` has the same effect, and the **Project instructions** setting in
  `/config` with the value `claude-md-and-agents-md` makes Claude read both kinds of files;
  we have not tested it.
- **Claude Code does not load `CLAUDE.md` from a session scratchpad folder** — that is
  how 2.1.332 works. Keep spaces and probes outside such folders.

## Plans

- A live probe of Claude Code and the sandbox on Linux.
- Every rule level and the guard for Codex.
- A probe of rule loading on several levels in `doctor.sh --probe`.
- An optional skill-switches mod — separately, marked with its version.

## Checks

`bash tests/run.sh` — syntax, hook tests, installer.
Before every push: `PRIVACY_PATTERNS=<file outside the repo> bash tests/privacy-scan.sh` —
a search for personal data in the files and the whole git history.

## License

MIT — see [LICENSE](LICENSE).
