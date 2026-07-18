# Brain2Git AutoFix Action

> Automatically fix GitHub issues using Claude Code CLI — triggered by the `autofix` label.

**One step-uses line.** Security checks, branching, Claude Code invocation, PR creation, and cleanup — all handled inside the action.

---

## Full Setup (One-Time, ~10 minutes)

Before you can use this action, you need a **self-hosted runner** — a Mac or Linux machine that stays powered on and runs GitHub Actions jobs locally. This is required because the action uses the Claude Code CLI, which needs to be installed and authenticated on the machine.

### Step 1: Register a self-hosted runner on your repo

1. Go to your GitHub repo → **Settings** → **Actions** → **Runners**
2. Click **New self-hosted runner**
3. Select your OS (e.g. **macOS**, **ARM64**)
4. GitHub will show you personalized commands with a **repo-specific token** — these are unique to your repo and cannot be scripted generically

On your Mac/Linux machine, run the commands GitHub shows you:

```bash
# 1. Create a directory for the runner
mkdir -p ~/actions-runner && cd ~/actions-runner

# 2. Download the runner (copy the EXACT URL from GitHub's page — it changes per version)
curl -o actions-runner-osx-arm64-X.X.X.tar.gz -L https://github.com/actions/runner/releases/download/vX.X.X/actions-runner-osx-arm64-X.X.X.tar.gz

# 3. Extract
tar xzf actions-runner-osx-arm64-X.X.X.tar.gz

# 4. Configure (copy the EXACT command from GitHub — it contains your repo token)
./config.sh --url https://github.com/YOUR-ORG/YOUR-REPO --token YOUR-TOKEN-FROM-GITHUB

# When prompted for labels, add: self-hosted,osx-arm64
```

> **Important:** The download URL, version number, and `--token` value are all shown on GitHub's "New self-hosted runner" page. Copy them from there — don't use the placeholder values above.

### Step 2: Install the runner as a background service

This keeps the runner alive across reboots without needing a terminal open:

```bash
cd ~/actions-runner
sudo ./svc.sh install
sudo ./svc.sh start
./svc.sh status   # Should show "active (running)"
```

### Step 3: Install and authenticate Claude Code CLI

```bash
# Install globally
npm install -g @anthropic-ai/claude-code

# Authenticate (opens browser — do this once, the runner reuses the session)
claude
```

> After running `claude` once and completing the browser login, every future Actions job on this runner will reuse that authentication automatically. No `ANTHROPIC_API_KEY` secret needed.

### Step 4: Add the workflow to your repo

Create `.github/workflows/autofix.yml` in the repo you want auto-fixed:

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

### Step 5: Test it

1. Create an issue on your repo (or use [Brain2Git](https://brain2git.vercel.app) to create one from a voice note)
2. Add the `autofix` label to the issue
3. Watch the **Actions** tab — a workflow run will start on your self-hosted runner
4. Within a few minutes, a PR should appear with the fix

---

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

## Helper Script

If you prefer a guided setup, run the included helper script which walks through Steps 1–3 interactively:

```bash
git clone https://github.com/akhiljimmy7/brain2git-autofix.git
cd brain2git-autofix
chmod +x setup-runner.sh
./setup-runner.sh
```

## Troubleshooting

| Problem | Solution |
|---------|----------|
| Runner shows "Offline" in GitHub | Run `cd ~/actions-runner && ./svc.sh status` — if stopped, run `sudo ./svc.sh start` |
| `claude: command not found` during workflow | The CLI needs to be installed globally: `npm install -g @anthropic-ai/claude-code` |
| Claude auth expired | Run `claude` interactively on the runner machine to re-authenticate |
| Workflow doesn't trigger | Make sure the issue has the exact label `autofix` (lowercase), and your workflow listens to both `opened` and `labeled` events |
| PR doesn't trigger CI | This is expected when using `GITHUB_TOKEN`. The action unsets it before `gh pr create` so your runner's own `gh` auth is used — make sure `gh auth login` is done on the runner |

## License

MIT — see [LICENSE](./LICENSE).

## Links

- [Brain2Git](https://brain2git.vercel.app) — Voice to GitHub Issues
- [Full setup guide](https://brain2git.vercel.app/blog/claude-code-autofix) — Blog post with detailed walkthrough
- [Claude Code docs](https://docs.anthropic.com/en/docs/claude-code)
