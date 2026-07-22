#!/usr/bin/env bash
# scripts/run.sh — Multi-pass Claude Code agent with quality feedback loop.
# Called by the composite action; expects env vars set by action.yml.
#
# Pipeline:
#   Pass 1: Implement the fix
#   Pass 2: Self-review — Claude reviews its own diff as a senior engineer
#   Pass 3: Address review — Claude fixes anything it flagged in the review
#   Quality gate: Run verify command, feed failures back for one more pass

set -euo pipefail

SCRIPTS_DIR="$(cd "$(dirname "$0")" && pwd)"

# ── Pass 1: Implement ──────────────────────────────────────────────────
echo "::group::Pass 1 — Implement fix"

IMPLEMENT_PROMPT="Fix GitHub issue #${ISSUE_NUMBER} in this repository.

## Step 1 — Read the issue
Run: gh issue view ${ISSUE_NUMBER} --json title,body,labels,comments

## Step 2 — Load context
1. Read CLAUDE.md at the repo root if it exists — that's your operating manual.
2. Scan the project structure to understand the architecture.
3. Understand the issue type: copy fix, bug, UX change, or structural change.

## Step 3 — Implement
Make the minimum change that resolves the issue. No scope creep.
- Follow existing patterns — don't introduce new abstractions.
- Match the existing code style exactly (naming, spacing, imports).
- Add or update tests if the project has them.
- Update documentation/comments if your change affects behavior.

## Step 4 — Verify
Run this project's type-check, test, and lint commands (see CLAUDE.md
or package.json scripts). Fix any failures before finishing.

## Non-negotiables
- Fix ONLY what the issue describes.
- No hardcoded secrets or credentials.
- No TODO/FIXME comments — finish what you start.
- No unrelated refactoring.

If the issue needs something you can't verify (e.g. a schema migration
you can't test), or is too ambiguous, comment on the issue explaining
why and stop. Do not guess and ship broken code."

if [[ -n "${CUSTOM_PROMPT:-}" ]]; then
  IMPLEMENT_PROMPT="${IMPLEMENT_PROMPT}

## Additional instructions
${CUSTOM_PROMPT}"
fi

echo "$IMPLEMENT_PROMPT"
echo "::endgroup::"

# Calculate per-pass timeout (total / 3, minimum 5 min)
PASS_TIMEOUT=$(( TIMEOUT_MINUTES / 3 ))
if [[ $PASS_TIMEOUT -lt 5 ]]; then PASS_TIMEOUT=5; fi

timeout "${PASS_TIMEOUT}m" claude \
  --allowedTools "$ALLOWED_TOOLS" \
  --model "$MODEL" \
  -p "$IMPLEMENT_PROMPT" || true

# Stage changes for the review pass to see
git add -A

# ── Pass 2: Self-Review ────────────────────────────────────────────────
echo "::group::Pass 2 — Self-review"

# Generate the diff for review
DIFF=$(git diff --cached --stat && echo "---" && git diff --cached)

REVIEW_PROMPT="You are a senior engineer reviewing a pull request that fixes GitHub issue #${ISSUE_NUMBER}.

## Your diff
\`\`\`diff
${DIFF}
\`\`\`

## Review checklist
Score each category PASS or FAIL with a one-line reason:

1. **Correctness** — Does this actually fix the issue? Any edge cases missed?
2. **Security** — Any hardcoded secrets, SQL injection, XSS, or unsafe input handling?
3. **Performance** — Any N+1 queries, unnecessary re-renders, or O(n²) loops?
4. **Error handling** — Are errors caught and surfaced properly? Any silent failures?
5. **Types** — Are types accurate and narrow? Any \`any\` casts that shouldn't be there?
6. **Tests** — Are existing tests updated? Should new tests be added?
7. **Style** — Does it match the existing codebase patterns and conventions?
8. **Completeness** — Are there TODOs, commented-out code, or half-finished work?

## Output format
Write your review as a markdown list. For any FAIL item, include a specific,
actionable fix instruction (file, line, what to change).

End with a summary line:
- ALL PASS — if every category passed
- NEEDS FIXES — if any category failed"

echo "Reviewing diff ($(echo "$DIFF" | wc -l) lines)..."
echo "::endgroup::"

REVIEW_OUTPUT=$(timeout "${PASS_TIMEOUT}m" claude \
  --allowedTools "Read,Grep,Glob" \
  --model "$MODEL" \
  -p "$REVIEW_PROMPT" 2>&1) || true

echo "::group::Review output"
echo "$REVIEW_OUTPUT"
echo "::endgroup::"

# Save review for the PR body later
echo "$REVIEW_OUTPUT" > /tmp/autofix-review-${ISSUE_NUMBER}.md

# ── Pass 3: Address Review (only if NEEDS FIXES) ──────────────────────
if echo "$REVIEW_OUTPUT" | grep -qi "NEEDS FIXES"; then
  echo "::group::Pass 3 — Addressing review feedback"

  ADDRESS_PROMPT="A senior engineer reviewed your changes for issue #${ISSUE_NUMBER} and found issues.

## Review feedback
${REVIEW_OUTPUT}

## Instructions
1. Read each FAIL item carefully.
2. Fix every issue the reviewer flagged — no skipping.
3. Run the project's type-check, test, and lint commands after fixing.
4. Do NOT introduce new issues while fixing the review feedback.

If a review comment is wrong or doesn't apply, explain why in a code comment
but don't ignore it silently."

  echo "$ADDRESS_PROMPT"
  echo "::endgroup::"

  timeout "${PASS_TIMEOUT}m" claude \
    --allowedTools "$ALLOWED_TOOLS" \
    --model "$MODEL" \
    -p "$ADDRESS_PROMPT" || true

  git add -A
fi

# ── Quality Gate: Run verify command ───────────────────────────────────
if [[ -n "${VERIFY_COMMAND:-}" ]]; then
  echo "::group::Quality gate — running: ${VERIFY_COMMAND}"

  VERIFY_OUTPUT=""
  VERIFY_EXIT=0
  VERIFY_OUTPUT=$(eval "$VERIFY_COMMAND" 2>&1) || VERIFY_EXIT=$?

  echo "$VERIFY_OUTPUT"
  echo "::endgroup::"

  if [[ $VERIFY_EXIT -ne 0 ]]; then
    echo "::warning::Quality gate failed (exit $VERIFY_EXIT). Running fix pass..."

    FIX_PROMPT="The project's verification command failed after your changes for issue #${ISSUE_NUMBER}.

## Command that failed
\`\`\`
${VERIFY_COMMAND}
\`\`\`

## Error output
\`\`\`
${VERIFY_OUTPUT}
\`\`\`

## Instructions
1. Read every error and warning carefully.
2. Fix each one. These are real failures, not false positives.
3. Re-run the command yourself to confirm it passes.
4. Do NOT comment out tests or disable lint rules to make errors go away."

    timeout "${PASS_TIMEOUT}m" claude \
      --allowedTools "$ALLOWED_TOOLS" \
      --model "$MODEL" \
      -p "$FIX_PROMPT" || true

    git add -A
  fi
fi

echo "✅ All passes complete."
