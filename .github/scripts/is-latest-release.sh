#!/usr/bin/env bash
# Usage: is-latest-release.sh <tag>
#
# Prints true if <tag> is the highest published full release, otherwise false.
# Floating tags (the kairos-init/k3s image tags) only move for the highest
# release, so that they don't depend on the order releases are published in,
# and a backport doesn't move them back.
set -euo pipefail

tag="$1"

# Drafts, pre-releases and tags left behind by deleted releases are not
# included, nor are tags of any other format, even if their release was
# (wrongly) marked as a full release.
if [ -n "${ACT:-}" ]; then
  # no GitHub API locally, so treat tags without a prerelease suffix as releases
  releases=$(git tag --list)
else
  releases=$(gh release list --limit 1000 --exclude-drafts --exclude-pre-releases \
    --json tagName --jq '.[].tagName')
fi
releases=$(grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' <<< "${releases}" || true)

highest=$(printf '%s\n%s\n' "${tag}" "${releases}" | grep -v '^$' | sort -V | tail -n 1)

if [ "${highest}" = "${tag}" ]; then
  echo true
else
  echo "::notice::${highest} is a higher release than ${tag}, so floating tags are not moved" >&2
  echo false
fi
