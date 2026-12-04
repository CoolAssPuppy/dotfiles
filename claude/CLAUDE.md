# Global instructions for Claude Code

The source of truth for the shared rules is `../AGENTS.md` at the repository
root. `claude/shared-rules.md` is a symlink to it (named so Codex does not
load a second AGENTS.md in this directory), and `setup.sh` links it into
`~/.claude/shared-rules.md`, so the import below resolves both here and in
`~/.claude/`. This file adds only what is specific to Claude Code: the imports
Claude Code expands. Edit shared rules in AGENTS.md, not here.

@shared-rules.md

## Rules (loaded with this file)

- @rules/code-style.md
- @rules/testing.md
- @rules/security.md
- @rules/typescript.md
- @rules/git.md
- @rules/supabase.md
- @rules/writing.md
- @rules/ambition.md
- @~/.claude/notion-memory.md - Shared Notion memory pointer (local only, not in this repo)

## Reference docs (read on demand)

Read these only when you need depth beyond the rules above:

- `~/.claude/docs/gitignore.md` - Standard .gitignore entries for new projects
- `~/.claude/docs/testing.md` - Full testing methodology with examples
- `~/.claude/docs/code-style.md` - Detailed code style guidelines
- `~/.claude/docs/typescript.md` - TypeScript guidelines
- `~/.claude/docs/workflow.md` - Development workflow (testing order, refactoring, commits)
- `~/.claude/docs/working-with-claude.md` - Claude collaboration guide
