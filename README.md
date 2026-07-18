# Brain2Git AutoFix Action

> Automatically fix GitHub issues using Claude Code CLI — triggered by the `autofix` label.

**3 lines of YAML.** Security checks, branching, Claude Code invocation, PR creation, and cleanup — all handled.

## Quick Start

### Prerequisites

1. A **self-hosted runner** (Mac or Linux) with the [Claude Code CLI](https://docs.anthropic.com/en/docs/claude-code) installed and authenticated.
2. The runner registered with labels: `self-hosted, osx-arm64` (or your OS equivalent).

> **New to self-hosted runners?** Run the included `setup-runner.sh` script — it walks you through the entire setup interactively.

### Usage

Create `.github/workflows/autofix.yml` in your repo:

```yaml
name: Brain2Git AutoFix

on:
  issues:
    types: [opened, labeled]

jobs:
  autofix:
    if: contains(github.event.issue.labels.*.name, 'autofix')
    runs-on: [self-hosted, osx-arm64]
    timeout-minutes: 30
    permissions:
      contents: write
      pull-requests: write
      issues: write
    steps:
      - uses: akhiljimmy7/brain2git-autofix@v1
```

That's it. Label any issue with `autofix` and a PR will appear.

## How It Works

```
Issue labeled "autofix"
  → Security check (sender must have write access)
  → Checkout repo + create fix branch
  → Install dependencies
  → Claude Code reads issue, loads CLAUDE.md, implements fix, runs tests
  → Commit + push + open PR
  → You review & merge
```

## Inputs

| Input | Default | Description |
|-------|---------|-------------|
| `model` | `claude-sonnet-4-6` | Claude model to use |
| `base-branch` | `main` | Branch to create the fix PR against |
| `allowed-tools` | `Bash,Read,Write,Edit,Grep,Glob` | Claude Code tool scope |
| `timeout` | `25` | Minutes before Claude is killed |
| `install-command` | `npm ci` | Dependency install command |
| `custom-prompt` | *(empty)* | Additional instructions appended to the default prompt |

### Example with all inputs

```yaml
- uses: akhiljimmy7/brain2git-autofix@v1
  with:
    model: claude-sonnet-4-6
    base-branch: develop
    install-command: pnpm install
    timeout: '20'
    custom-prompt: |
      This is a Next.js 14 app with App Router.
      Always run `pnpm lint` and `pnpm typecheck` before finishing.
```

## Works With Brain2Git

This action pairs perfectly with [Brain2Git](https://brain2git.vercel.app) — record a voice note, toggle AutoFix on, and a PR appears without opening your laptop.

But **you don't need Brain2Git** to use this action. Any tool or person that adds the `autofix` label to an issue will trigger it.

## Security

> ⚠️ **Self-hosted runners execute code on YOUR machine.** Only use this on repos where you trust everyone with write access.

Built-in protections:
- **Permission check runs first** — before any code is checked out. Only users with `write` or `admin` access can trigger a run.
- **Scoped tools** — Claude Code is restricted to `Bash,Read,Write,Edit,Grep,Glob` by default.
- **PR only, never merge** — a human always reviews the diff before it lands.
- **Timeout** — prevents runaway jobs from hogging your machine.
- **Workspace cleanup** — temporary branches and build artifacts are removed after every run.

## Setting Up a Self-Hosted Runner

Run the included helper script:

```bash
curl -sL https://raw.githubusercontent.com/akhiljimmy7/brain2git-autofix/main/setup-runner.sh | bash
```

Or clone the repo and run it locally:

```bash
git clone https://github.com/akhiljimmy7/brain2git-autofix.git
cd brain2git-autofix
chmod +x setup-runner.sh
./setup-runner.sh
```

## License

MIT — see [LICENSE](./LICENSE).

## Links

- [Brain2Git](https://brain2git.vercel.app) — Voice to GitHub Issues
- [Full setup guide](https://brain2git.vercel.app/blog/claude-code-autofix) — Blog post with detailed walkthrough
- [Claude Code docs](https://docs.anthropic.com/en/docs/claude-code)
