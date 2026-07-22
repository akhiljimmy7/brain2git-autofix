# Brain2Git AutoFix Action

> Automatically fix GitHub issues using Claude Code CLI — with built-in self-review and quality gates.

**Not a single-pass hack.** This action runs a 3-pass pipeline: implement → self-review → address feedback — then verifies everything passes your project's own checks before opening the PR.

---

## What Makes This Different

Most "AI fix" automations do a single pass and throw the result at you. This one reviews its own work:

```
Pass 1: Implement     → Claude reads the issue, understands the codebase, writes the fix
Pass 2: Self-Review   → Claude reviews its own diff against an 8-point checklist
Pass 3: Fix Feedback  → If the review found issues, Claude fixes them
Quality Gate           → Runs your verify command; if it fails, Claude gets one more try
```

Every PR includes a **self-review report** so you can see exactly what Claude checked and whether it found anything.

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
4. Within a few minutes, a PR should appear with the fix and a self-review report

---

## Inputs

| Input | Default | Description |
|-------|---------|-------------|
| `model` | `claude-sonnet-4-6` | Claude model to use |
| `base-branch` | `main` | Branch to create the fix PR against |
| `allowed-tools` | `Bash,Read,Write,Edit,Grep,Glob` | Claude Code tool scope |
| `timeout` | `25` | Total minutes for all passes (split across implement, review, and fix) |
| `install-command` | `npm ci` | Dependency install command |
| `verify-command` | *(empty)* | Command to verify the fix (e.g. `npm run typecheck && npm test`). If it fails, Claude gets one more pass to fix the errors. |
| `custom-prompt` | *(empty)* | Additional instructions appended to the default prompt |

### Recommended setup with verify command

```yaml
- uses: akhiljimmy7/brain2git-autofix@v1
  with:
    verify-command: 'npm run typecheck && npm test && npm run lint'
    custom-prompt: |
      This is a Next.js 14 app with App Router.
      Follow existing patterns in the codebase.
```

### Example: Python project

```yaml
- uses: akhiljimmy7/brain2git-autofix@v1
  with:
    install-command: 'pip install -r requirements.txt'
    verify-command: 'python -m pytest && python -m mypy .'
    custom-prompt: |
      This is a FastAPI project. Follow PEP 8 and type-hint everything.
```

## The Self-Review Checklist

Every PR includes a review report where Claude scored its own diff against these 8 categories:

| # | Category | What it checks |
|---|----------|---------------|
| 1 | **Correctness** | Does the fix actually resolve the issue? Edge cases? |
| 2 | **Security** | Hardcoded secrets, injection, XSS, unsafe input? |
| 3 | **Performance** | N+1 queries, unnecessary re-renders, O(n²) loops? |
| 4 | **Error handling** | Errors caught and surfaced? Silent failures? |
| 5 | **Types** | Types accurate and narrow? Unnecessary `any` casts? |
| 6 | **Tests** | Existing tests updated? New tests needed? |
| 7 | **Style** | Matches existing codebase patterns and conventions? |
| 8 | **Completeness** | TODOs, commented-out code, half-finished work? |

If any category fails, Claude automatically runs a third pass to address the feedback before the PR is opened.

## Works With Brain2Git

This action pairs perfectly with [Brain2Git](https://brain2git.vercel.app) — record a voice note, toggle AutoFix on, and a reviewed PR appears without opening your laptop.

But **you don't need Brain2Git** to use this action. Any tool or person that adds the `autofix` label to an issue will trigger it.

## Security

> ⚠️ **Self-hosted runners execute code on YOUR machine.** Only use this on repos where you trust everyone with write access.

Built-in protections:
- **Permission check runs first** — before any code is checked out. Only users with `write` or `admin` access can trigger a run.
- **Scoped tools** — Claude Code is restricted to `Bash,Read,Write,Edit,Grep,Glob` by default.
- **PR only, never merge** — a human always reviews the diff before it lands.
- **Timeout** — prevents runaway jobs from hogging your machine.
- **Workspace cleanup** — temporary branches, build artifacts, and review files are removed after every run.

## Troubleshooting

| Problem | Solution |
|---------|----------|
| Runner shows "Offline" in GitHub | Run `cd ~/actions-runner && ./svc.sh status` — if stopped, run `sudo ./svc.sh start` |
| `claude: command not found` during workflow | The CLI needs to be installed globally: `npm install -g @anthropic-ai/claude-code` |
| Claude auth expired | Run `claude` interactively on the runner machine to re-authenticate |
| Workflow doesn't trigger | Make sure the issue has the exact label `autofix` (lowercase), and your workflow listens to both `opened` and `labeled` events |
| PR doesn't trigger CI | This is expected when using `GITHUB_TOKEN`. The action unsets it before `gh pr create` so your runner's own `gh` auth is used — make sure `gh auth login` is done on the runner |
| Timeout on large issues | Increase `timeout` input (default 25 min is split across 3 passes). Set `timeout: '45'` and `timeout-minutes: 60` on the job |

## License

MIT — see [LICENSE](./LICENSE).

## Links

- [Brain2Git](https://brain2git.vercel.app) — Voice to GitHub Issues
- [Full setup guide](https://brain2git.vercel.app/blog/claude-code-autofix) — Blog post with detailed walkthrough
- [Claude Code docs](https://docs.anthropic.com/en/docs/claude-code)
