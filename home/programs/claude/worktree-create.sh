#!/usr/bin/env bash
set -euo pipefail

# Claude Code WorktreeCreate hook.
#
# stdin:  JSON with at least `name` and `cwd` (see Claude Code hooks docs)
# stdout: absolute path of the created worktree, as the last line
#
# Creates `.claude/worktrees/<name>` checked out on a new `feature/<name>`
# branch based on the repository's HEAD. If `feature/<name>` already exists,
# the worktree is checked out on that existing branch instead.

input="$(cat)"

name="$(jq -r '.name // empty' <<<"$input")"
cwd="$(jq -r '.cwd // empty' <<<"$input")"

if [[ -z "$name" || -z "$cwd" ]]; then
  echo "worktree-create: missing 'name' or 'cwd' in hook input" >&2
  exit 1
fi

if [[ ! "$name" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
  echo "worktree-create: invalid worktree name: ${name}" >&2
  echo "worktree-create: only letters, digits, '.', '_', and '-' are allowed" >&2
  exit 1
fi

root="$(git -C "$cwd" rev-parse --show-toplevel)"
branch="feature/${name}"
worktree="${root}/.claude/worktrees/${name}"

if [[ -e "$worktree" ]]; then
  echo "worktree-create: already exists: ${worktree}" >&2
  exit 1
fi

mkdir -p "${root}/.claude/worktrees"

if git -C "$root" show-ref --verify --quiet "refs/heads/${branch}"; then
  git -C "$root" worktree add "$worktree" "$branch" >&2
else
  git -C "$root" worktree add -b "$branch" "$worktree" HEAD >&2
fi

printf '%s\n' "$worktree"
