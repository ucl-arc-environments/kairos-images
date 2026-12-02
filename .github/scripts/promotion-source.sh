#!/usr/bin/env bash
# Usage: promotion-source.sh [--optional] <tag>
#
# Prints the published pre-release that a full release <tag> promotes: the
# highest <tag>-* pre-release on the same commit. Its images are retagged rather
# than rebuilt, so that the published images are the ones that were tested.
# Prints nothing if <tag> is itself a pre-release, and fails if a full release
# has no pre-release to promote, unless --optional is given, in which case it
# prints nothing and the full release is built.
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
  prereleases=$(gh release list --limit 1000 --exclude-drafts \
    --json tagName,isPrerelease --jq '.[] | select(.isPrerelease) | .tagName')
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

echo "${source}"
