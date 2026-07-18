#!/usr/bin/env bash
# scripts/run.sh — Invokes Claude Code CLI with the autofix prompt.
# Called by the composite action; expects env vars set by action.yml.

set -euo pipefail

PROMPT="Fix GitHub issue #${ISSUE_NUMBER} in this repository.

## Step 1 — Read the issue
Run: gh issue view ${ISSUE_NUMBER} --json title,body,labels,comments

## Step 2 — Load context
1. Read CLAUDE.md at the repo root if it exists — that's your operating manual.
2. Understand the issue type: copy fix, bug, UX change, or structural change.

## Step 3 — Implement
Make the minimum change that resolves the issue. No scope creep.

## Step 4 — Verify
Run this project's type-check, test, and lint commands (see CLAUDE.md
or package.json scripts). Fix any failures before finishing.

## Non-negotiables
- Fix ONLY what the issue describes.
- No hardcoded secrets.
- Follow the existing code style — don't introduce new patterns.

If the issue needs something you can't verify (e.g. a schema migration
you can't test), or is too ambiguous, comment on the issue explaining
why and stop. Do not guess and ship broken code."

# Append custom prompt if provided
if [[ -n "${CUSTOM_PROMPT:-}" ]]; then
  PROMPT="${PROMPT}

## Additional instructions
${CUSTOM_PROMPT}"
fi

echo "::group::Claude Code prompt"
echo "$PROMPT"
echo "::endgroup::"

# Run with timeout
timeout "${TIMEOUT_MINUTES}m" claude \
  --allowedTools "$ALLOWED_TOOLS" \
  --model "$MODEL" \
  -p "$PROMPT"
