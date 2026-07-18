#!/usr/bin/env bash
# setup-runner.sh — installs a GitHub Actions self-hosted runner on macOS (arm64)
# and the Claude Code CLI it will use to auto-fix issues.
#
# You still need to do two things manually (can't be scripted safely/generically):
#   1. Get YOUR repo-specific registration token from:
#      GitHub repo → Settings → Actions → Runners → New self-hosted runner
#      GitHub shows the exact ./config.sh command with a token embedded —
#      copy that command and run it where this script tells you to.
#   2. Authenticate the claude CLI interactively once (opens a browser).
#
# Usage: chmod +x setup-runner.sh && ./setup-runner.sh

set -euo pipefail

RUNNER_DIR="$HOME/actions-runner"
RUNNER_VERSION_HINT="Check the latest version number shown on your repo's
  Settings → Actions → Runners → New self-hosted runner page — the download
  URL and checksum are version-specific and change often, so we don't hardcode
  them here."

echo "== 1/3 — GitHub Actions runner =="
echo "$RUNNER_VERSION_HINT"
mkdir -p "$RUNNER_DIR"
cd "$RUNNER_DIR"
echo "→ Now go copy the 'Download' + 'Configure' commands from GitHub's"
echo "  New self-hosted runner page and run them in: $RUNNER_DIR"
echo "  When prompted for labels, add: self-hosted,osx-arm64"
echo ""
read -rp "Press Enter once you've run config.sh and the runner is registered... "

echo "== 2/3 — Install as a background service (always on) =="
sudo ./svc.sh install
sudo ./svc.sh start
./svc.sh status

echo "== 3/3 — Install Claude Code CLI =="
if ! command -v claude &> /dev/null; then
  npm install -g @anthropic-ai/claude-code
fi
echo "→ Run 'claude' once manually to complete browser-based authentication."
echo "  The runner service reuses this login for every job — no API key secret needed."

echo ""
echo "Done. Verify everything with:"
echo "  cd $RUNNER_DIR && ./svc.sh status"
echo "  claude --version"
