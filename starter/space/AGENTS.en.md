# AGENTS.md — rules of the space {{SPACE}}

Read by every AI agent working in this folder. Adds to the global rules and never
weakens them. Edited only by global-master on the owner's command; space-master
prepares proposals.

## Entry
Check the working folder and git root. Read the project's `AGENTS.md`, its entry
point and the needed part of its plan. Re-check when you switch projects.
No `CLAUDE.md` inside the space (rule 5).

## Addressing (Johnny.Decimal by default)
| Address | Purpose |
| --- | --- |
| `00-09-system` | index, registry of projects, inbox |
| `10-19-projects` | projects: category = direction, ID = project |
| `20-89-…` | your own areas |
| `90-99-archive` | closed work and `99-to-delete` (the trash) |

- Category `.00` is its index, `.01` its inbox, working IDs start at `.10`.
- ID numbers are permanent. A new ID is registered by space-master in both indexes.
- System folder names: `a-z`, digits, hyphens; up to 40 characters.

## Project skeleton (create a folder when there is material for it)
| Folder | Holds |
| --- | --- |
| `docs/` | analysis, specs, decisions, `risk-register.md` |
| `sources/` | unchanged originals |
| `data/` | exports, measurements, logs, build inputs |
| `code/` | the project's own git repository |
| `output/` | built results to view or hand over |
| `archive/` | material taken out of work inside this ID |

Depth from the space root ≤ 6 levels.

## Trash, not deletion
Duplicates and outdated copies are proposed for moving to `90-99-archive/99-to-delete/`
with old path, new path and reason. A human deletes.

## Git
The space has its own git root; each project's `code/` is a separate repository.
Before a commit check private data, secrets, large files.
