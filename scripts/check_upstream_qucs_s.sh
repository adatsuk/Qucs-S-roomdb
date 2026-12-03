#!/usr/bin/env bash
# Compare the last-merged upstream tip (UPSTREAM_QUCS_S) to ra3xdh/qucs_s@current.
#
# Exit 0  — up to date (or ONLY_WARN=1 and behind)
# Exit 1  — behind upstream (default) or script error
# Exit 2  — could not determine SHAs / API failure
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STATE_FILE="${STATE_FILE:-$ROOT/UPSTREAM_QUCS_S}"
ONLY_WARN="${ONLY_WARN:-0}"

if [[ ! -f "$STATE_FILE" ]]; then
  echo "error: missing $STATE_FILE" >&2
  exit 2
fi

repo="$(sed -n 's/^REPO=//p' "$STATE_FILE" | head -n1)"
branch="$(sed -n 's/^BRANCH=//p' "$STATE_FILE" | head -n1)"
merged="$(sed -n 's/^SHA=//p' "$STATE_FILE" | head -n1)"
repo="${repo:-ra3xdh/qucs_s}"
branch="${branch:-current}"

if [[ -z "$merged" ]]; then
  echo "error: could not parse SHA from $STATE_FILE" >&2
  exit 2
fi

api_url="https://api.github.com/repos/${repo}/commits/${branch}"
hdr=(-H "Accept: application/vnd.github+json" -H "X-GitHub-Api-Version: 2022-11-28")
if [[ -n "${GITHUB_TOKEN:-${GH_TOKEN:-}}" ]]; then
  hdr+=(-H "Authorization: Bearer ${GITHUB_TOKEN:-$GH_TOKEN}")
fi

json="$(curl -fsSL "${hdr[@]}" "$api_url")" || {
  echo "error: failed to fetch $api_url" >&2
  exit 2
}

latest="$(printf '%s' "$json" | sed -n 's/.*"sha"[[:space:]]*:[[:space:]]*"\([0-9a-f]\{40\}\)".*/\1/p' | head -n1)"
if [[ -z "$latest" ]]; then
  echo "error: no commit sha in GitHub commits/${branch} response" >&2
  exit 2
fi

echo "Merged upstream tip : $merged  ($STATE_FILE)"
echo "Upstream ${branch}   : $latest  ($repo)"

if [[ "$merged" == "$latest" ]]; then
  echo "OK: ROOM fork tracks the latest upstream/${branch}."
  exit 0
fi

echo "BEHIND: upstream/${branch} moved to $latest; last merge recorded $merged."
echo "Action: merge upstream/${branch} into main and update UPSTREAM_QUCS_S."
if [[ "$ONLY_WARN" == "1" ]]; then
  exit 0
fi
exit 1
