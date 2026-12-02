#!/usr/bin/env bash
# Usage: full-releases.sh <tag-glob>
#
# Prints the tags of the published full releases matching <tag-glob>, one per
# line. Drafts, pre-releases and tags left behind by deleted releases are not
# included, nor are tags with a prerelease suffix, even if their release was
# (wrongly) marked as a full release.
set -euo pipefail

glob="$1"

if [ -n "${ACT:-}" ]; then
  # no GitHub API locally, so treat tags without a prerelease suffix as releases
  git tag --list "${glob}" | grep -v -- '-[^/]*$' || true
  exit 0
fi

gh release list --limit 1000 --exclude-drafts --exclude-pre-releases \
  --json tagName --jq '.[].tagName' |
  while read -r release; do
    # shellcheck disable=SC2254 # match the tag glob
    case "${release}" in
      ${glob}) [[ "${release##*/}" == *-* ]] || echo "${release}" ;;
    esac
  done
