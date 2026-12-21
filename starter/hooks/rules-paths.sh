# rules-paths.sh — the only place for settings shared by all hooks.
# Единственное место настроек, общих для всех хуков.
# Read by: session-start.sh, rules-guard.sh, rules-watch.sh, bin/doctor.sh.
# Regular expressions are ERE, matched against lower-case paths.

# Language of hook messages: ru | en
RP_LANG="${RP_LANG:-en}"

# Project ID folder pattern (Johnny.Decimal by default: 12.34-name, 12.34.10-name).
# Change it here only.
RP_ID='^[0-9]{2}\.[0-9]{2}(\.[0-9]{2})?-'

# Inside ~/.claude (path relative to ~/.claude/): only global-master edits these.
RP_GLOBAL='^(claude\.md|roles\.md|settings[^/]*\.json|\.gitignore|(hooks|mods|skills|agents|rules|bin)(/|$))'
# Same list as git pathspecs (for git status in ~/.claude).
RP_GLOBAL_SPEC='CLAUDE.md roles.md settings*.json .gitignore hooks mods skills agents rules bin'

# Rule-file names inside spaces (level is decided by place: space root, ID, code/).
RP_NAME='^(agents|claude|gemini|qwen)\.md$'
# The same names as plain files, for the sandbox list (bin/sandbox-rules.sh).
RP_FILES='AGENTS.md CLAUDE.md GEMINI.md QWEN.md roles.md'
# Project master number: only <ID>/roles.md.
RP_ROLES='^roles\.md$'
# Claude settings and hooks inside a space.
RP_LOCAL='/\.claude/(settings[^/]*\.json|hooks(/|$))'
# Same as git pathspecs for spaces and project repositories.
RP_SPACE_SPEC=":(glob,icase)**/agents.md :(glob,icase)**/claude.md :(glob,icase)**/gemini.md :(glob,icase)**/qwen.md :(glob)**/roles.md :(glob)**/.claude/settings*.json :(glob)**/.claude/hooks/**"

# Candidate paths in a shell command text.
RP_TOKEN="((agents|claude|gemini|qwen|roles)\.md|settings[^] '\"/,;&|)]*\.json|\.gitignore|(hooks|mods|skills|agents|rules|bin)(/[^] '\",;&|)]*)?)"
