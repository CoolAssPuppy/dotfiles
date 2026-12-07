# Dotfiles

Personal dotfiles that Prashant Sridharan uses on all of his Macs. Includes shell configurations, machine setup scripts, Claude Code agents, skills, commands, and prompts for developer marketing workflows.

The Claude files are derived from best practices found on the Internet plus distillations of Prashant's best-selling book about marketing: [Picks and Shovels: Marketing to Developers During the AI Gold Rush](https://www.picksandshovels.dev).

## Directory structure

```
dotfiles/
├── AGENTS.md                  # Shared rules for every agent (source of truth)
├── claude/                    # Claude Code AI assistant configuration
│   ├── CLAUDE.md              # Claude Code imports; shared rules come from AGENTS.md
│   ├── agents/                # Autonomous development agents
│   ├── commands/              # Slash commands for workflows
│   ├── docs/                  # Reference documentation
│   ├── skills/                # Developer marketing expertise
│   └── work-prompts/          # Standalone prompts for content creation
└── machine-setup/             # macOS development environment setup
    ├── dev-install.sh         # Fresh machine setup script
    ├── dev-update.sh          # Update existing installation
    ├── brew-sync.sh           # Trust taps, install and upgrade from the Brewfile
    ├── sparkle-apps.sh        # Install Rex and the Strategic Nerds apps from their update feeds
    ├── macos-defaults.sh      # Dock, Finder, trackpad, region, login items, default browser, power
    ├── setup-mobile.sh        # Android SDK, emulators and iOS runtime check
    ├── link-codex.sh          # Mirror Claude skills and rules into Codex
    ├── lib.sh                 # Shared status output
    ├── Brewfile               # Homebrew packages, casks, VS Code extensions
    └── dotfiles/              # Shell, git, SSH, editor and terminal config
        ├── .zshrc             # Zsh config with git prompt and nvm auto-switch
        ├── .bash_profile      # Bash config
        ├── .gitconfig         # Git identity, defaults and LFS filters
        ├── config             # SSH config
        ├── zed/               # Zed editor settings
        └── rex/               # Rex terminal keybindings and layout script
```

`dev-install.sh` symlinks everything in `machine-setup/dotfiles/` into place, backing up
anything already there to `~/.dotfiles-backup/<timestamp>/`. Machine-specific shell config
that should not be tracked goes in `~/.zshrc.d/*.zsh`, which `.zshrc` sources automatically.

## Machine setup

Scripts and configurations for setting up a new Mac development environment.

```bash
# Fresh install
./machine-setup/dev-install.sh

# Update existing
./machine-setup/dev-update.sh
```

Both scripts are idempotent. `dev-install.sh` sets up a fresh machine end to end;
`dev-update.sh` brings an existing one current. Each step prints a green check, and a
failing step prints the full error output and stops.

The Brewfile includes development tools, applications, fonts, and VS Code extensions.
`brew bundle` installs and upgrades everything in it, so the Brewfile is the single
source of truth for what is on the machine. Apps that are not in Homebrew (Rex, Link
Opener, Mail Notifier, MeetingNotifier) are listed in `sparkle-apps.sh` and update
themselves after the first install.

`dev-install.sh` ends by running `macos-defaults.sh`, which sets the Dock apps and
size, Finder view, tap to click, region and clock, login items, Chrome as the default
browser, and power settings. Chrome asks you to confirm in a dialog, and the power
settings ask for your admin password. Mac App Store apps such as Pure Paste are
installed by hand. Run it alone to reapply them. Display resolution is not
scripted because it depends on the displays attached.

`setup-mobile.sh` installs the Android SDK packages the apps build with (API 35, 36
and 37, NDK 27.3, CMake 3.22.1) and creates the Pixel_9_Pro_XL, Recto_Pixel and
Medium_Phone_API_36.1 emulators. It is separate because the Android licenses and
Xcode setup need your input.

For the four-app Mac mini setup, follow [Mac mini development setup](machine-setup/MAC-MINI.md). It covers Xcode, Android SDKs, accounts, repositories, and release credentials.

## Shell configurations

`machine-setup/dotfiles/` contains the zsh and bash configurations:

- Git branch display in prompt
- Color-coded ls output
- Custom aliases, including `killdev` to stop stray dev servers
- `gitsync` helper function for quick commits
- Automatic Node version switching from `.nvmrc`

## Claude Code configuration

Configuration for [Claude Code](https://claude.ai/claude-code), Anthropic's AI coding assistant.

### Master configuration (AGENTS.md and CLAUDE.md)

`AGENTS.md` at the repository root holds the shared rules for every agent. `claude/CLAUDE.md` imports it (through the `claude/shared-rules.md` symlink) and adds the Claude Code `@rules` imports. Together with the rule files they define coding standards including:

- TypeScript/Swift best practices
- Test-driven development requirements
- Supabase and Next.js conventions
- Security standards and RLS policies
- File size and architecture guidelines

### Agents

Autonomous agents that handle specific development tasks:

| Agent | Purpose |
|-------|---------|
| `test-guardian` | Plans tests and checks them against the E2E-first testing rules |
| `ts-enforcer` | TypeScript best practices and type safety |
| `docs-guardian` | Documentation quality standards |
| `refactor-scan` | Identifies code improvement opportunities |
| `wip-guardian` | Work-in-progress tracking across sessions |
| `adr` | Architecture decision records |
| `learn` | Captures learnings into CLAUDE.md |
| `use-case-data-patterns` | Maps use cases to data architecture |

### Commands

Slash commands for common workflows:

| Command | Purpose |
|---------|---------|
| `/clean-and-refactor` | Codebase cleanup and refactoring |
| `/add-tests` | Comprehensive test implementation |
| `/verify-supabase` | Supabase security and best practices audit |
| `/app-store-prep` | iOS/macOS App Store deployment automation |
| `/new-blog` | Data-driven blog post creation |
| `/check-seo-aeo` | SEO and AI engine optimization audit |

### Skills

Developer marketing expertise based on the "Picks and Shovels" methodology:

| Skill | Purpose |
|-------|---------|
| `positioning` | Product positioning and messaging frameworks |
| `competitive-analysis` | Battle cards and competitor teardowns |
| `content-strategy` | Developer content planning |
| `blog-post-ideation` | Data-driven content ideation |
| `webinar-planning` | Technical webinar execution |
| `launch` | Product launch campaigns |
| `gtm-strategy` | Go-to-market strategy (PLG, SLG, hybrid) |
| `ios-macos-deployment` | Fastlane and App Store deployment |

### Work prompts

Standalone prompts for developer marketing content creation:

- `case-study-prompt` - Customer success stories
- `competitive-analysis-prompt` - Competitor research
- `content-strategy-prompt` - Content planning
- `developer-persona-prompt` - Persona development
- `event-brief-prompt` - Event planning documents
- `go-to-market-plan-prompt` - GTM planning
- `positioning-framework-prompt` - Positioning exercises
- `product-detail-page-prompt` - Product page copy
- `product-launch-blog-prompt` - Launch announcements
- `remotion-video-prompt` - Video scripting
- `sales-email-prompt` - Sales outreach
- `thought-leadership-blog-prompt` - Opinion pieces
- `webinar-planning-prompt` - Webinar content

### Reference documentation

The `docs/` directory contains detailed guides on testing, TypeScript, code style, and workflow patterns.

## Installation

### Machine setup

Run the install script for a fresh Mac:

```bash
./machine-setup/dev-install.sh
```

### Claude Code

`dev-install.sh` symlinks `claude/` into `~/.claude/` for you. To do it on its own:

```bash
./claude/setup.sh
```

## Learn more

The developer marketing skills in this repository are based on methodologies from:

- [Strategic Nerds](https://www.strategicnerds.com) - Blog covering developer marketing, DevRel, and go-to-market strategy
- [Picks and Shovels](https://www.picksandshovels.dev) - The definitive resource for technical marketing during the AI gold rush

## License

MIT
