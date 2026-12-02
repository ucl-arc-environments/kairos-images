#!/usr/bin/env bash
# Usage: is-latest-release.sh <tag> <tag-glob>
#
# Prints true if <tag> is the highest published full release matching
# <tag-glob>, otherwise false. Floating tags (latest, and the kairos-init/k3s
# image tags) only move for the highest release, so that they don't depend on
# the order releases are published in, and a backport doesn't move them back.
set -euo pipefail

tag="$1"
glob="$2"

if [[ "${tag##*/}" == *-* ]]; then
  echo false
  exit 0
fi

releases=$("$(dirname "$0")/full-releases.sh" "${glob}")
highest=$(printf '%s\n%s\n' "${tag}" "${releases}" | grep -v '^$' | sort -V | tail -n 1)

if [ "${highest}" = "${tag}" ]; then
  echo true
else
  echo "::notice::${highest} is a higher release than ${tag}, so floating tags are not moved" >&2
  echo false
fi
