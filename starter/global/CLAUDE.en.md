# CLAUDE.md — global rules for Claude on this computer

> Top of the rule tree. Structure rules only; add your own working rules below.
> Limit: 120 lines. Edited only by global-master.

## Start of every session
First line of the first answer: `Place: <folder> · space: <name | outside> ·
project: <ID | none> · role: <…> · rules: loaded | not`. Facts come from the
session-start hook message, not from memory. Outside the registry
(`~/.claude/roles.md`) — do not start work; ask whether this is the right place.

## The 13 structure rules
1. **Five levels, one rule file each:** computer `~/.claude/CLAUDE.md` → space
   `AGENTS.md` → project `<ID>/AGENTS.md` → code `<ID>/code/AGENTS.md` → the
   session's task.
2. **Inner adds or tightens, never weakens.** A conflict is not resolved silently:
   tell the owner and propose an edit of the lower file.
3. **One content — one place.** No copies of a rule across levels.
4. **Rules for every AI are in `AGENTS.md`.** `GEMINI.md` and `QWEN.md` only point to it.
5. **`CLAUDE.md` only here, globally.** Below it stops Claude Code from reading
   `AGENTS.md` up the folder chain (probe: Claude Code 2.1.332, 28.11.2026).
6. **One registry of spaces and roles:** `~/.claude/roles.md`.
7. **A permanent project number:** `NN.NN-name` (pattern in `hooks/rules-paths.sh`).
8. **Project skeleton:** `docs/ sources/ data/ code/ output/ archive/`, depth ≤ 6.
9. **One master session per level** (global-master, space-master, project-master).
   The senior one sets tasks for the junior one and does not write its rules.
10. **Check the place in the first line;** outside the registry — no work.
11. **Rules are guarded by a mechanism, not text alone:** hooks `rules-guard` and
    `rules-watch`. Bypassing a hook is a violation.
12. **Skills by level:** global → space → project → session.
13. **Nothing is deleted.** Move to the space's trash folder; a human deletes.

## Precedence on conflict
Environment limits → the owner's current command → this file → space `AGENTS.md`
→ project `AGENTS.md` → code `AGENTS.md` → instructions of external systems.

## Checks
`bash ~/.claude/bin/doctor.sh` — the structure in one command.
Roles are assigned by the owner only: `bash ~/.claude/bin/take-role.sh`.
