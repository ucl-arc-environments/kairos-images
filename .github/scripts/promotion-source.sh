#!/usr/bin/env bash
# Usage: promotion-source.sh [--optional] <tag>
#
# Prints the published pre-release that a full release <tag> promotes: the
# highest <tag>-* pre-release on the same commit. Its images are retagged rather
# than rebuilt, so that the published images are the ones that were tested.
# Prints nothing if <tag> is itself a pre-release, and fails if a full release
# has no pre-release to promote, unless --optional is given, in which case it
# prints nothing and the full release is built. Also fails if the pre-release's
# publish run did not succeed, after waiting for it to finish.
set -euo pipefail

optional=false
if [ "$1" = "--optional" ]; then
  optional=true
  shift
fi
tag="$1"

if [[ "${tag##*/}" == *-* ]]; then
  exit 0
fi

if [ -n "${ACT:-}" ]; then
  # no GitHub API locally, so treat tags with a prerelease suffix as pre-releases
  prereleases=$(git tag --list "${tag}-*")
else
  # match on the suffix rather than the pre-release flag, so that a pre-release
  # that was (wrongly) marked as a full release can still be promoted
  prereleases=$(gh release list --limit 1000 --exclude-drafts \
    --json tagName --jq '.[].tagName')
fi

commit=$(git rev-parse "${tag}^{commit}")
source=""
while read -r prerelease; do
  case "${prerelease}" in
    "${tag}"-*) ;;
    *) continue ;;
  esac
  if [ "$(git rev-parse "${prerelease}^{commit}" 2>/dev/null)" = "${commit}" ]; then
    source="${prerelease}"
  else
    echo "::notice::${prerelease} is not on the same commit as ${tag}, so it is not promoted" >&2
  fi
done < <(sort -V <<< "${prereleases}")

if [ -z "${source}" ] && [ "${optional}" = "false" ]; then
  echo "::error::There is no published pre-release of ${tag} on the same commit. Release and test a pre-release (e.g. ${tag}-rc.1) first, then release ${tag} from the same commit." >&2
  exit 1
fi

# Only promote a pre-release whose publish run succeeded, waiting for one that
# is still running, so that its images exist before they are retagged. Any
# successful run counts: marking the pre-release as a full release and back
# adds later, failed runs for the same tag.
if [ -n "${source}" ] && [ -z "${ACT:-}" ]; then
  # owner/repo/.github/workflows/publish-kairos.yaml@refs/... -> publish-kairos.yaml
  workflow="${GITHUB_WORKFLOW_REF%%@*}"
  workflow="${workflow##*/}"
  if ! runs=$(gh run list --workflow "${workflow}" --event release --branch "${source}" \
    --limit 20 --json databaseId,status,conclusion); then
    echo "::error::Could not list the ${workflow} runs for ${source}." >&2
    exit 1
  fi
  if [ -z "$(jq -r 'map(select(.conclusion == "success")) | .[0].databaseId // empty' <<< "${runs}")" ]; then
    run=$(jq -r 'map(select(.status != "completed")) | .[0].databaseId // empty' <<< "${runs}")
    if [ -z "${run}" ]; then
      echo "::error::No ${workflow} run for ${source} succeeded, so its images may not exist. Re-run it, or release a new pre-release, before releasing ${tag}." >&2
      exit 1
    fi
    if ! gh run watch "${run}" --exit-status --interval 30 --compact >&2; then
      echo "::error::The ${workflow} run for ${source} did not succeed. Re-run it, or release a new pre-release, before releasing ${tag}." >&2
      exit 1
    fi
  fi
fi

echo "${source}"
