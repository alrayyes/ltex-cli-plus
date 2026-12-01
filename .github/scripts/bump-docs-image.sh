#!/bin/sh
# Pins the image docs.yml lints with to the version the Dockerfile names, once
# ghcr.io has it. The digest only exists after that version's bump has merged
# and published, so it can't ride in the same pull request.
#
# usage: bump-docs-image.sh [Dockerfile] [docs.yml]
set -eu

dockerfile=${1:-Dockerfile}
workflow=${2:-.github/workflows/docs.yml}
repo=alrayyes/ltex-cli-plus

version=$(grep -m1 '^ARG LTEX_VERSION=' "$dockerfile" | cut -d= -f2)
if [ -z "$version" ]; then
  echo "no ARG LTEX_VERSION in $dockerfile" >&2
  exit 1
fi

pin="image: ghcr\.io/$repo:\([^@ ]*\)@sha256:[0-9a-f]\{64\}"
pinned=$(sed -n "s|.*$pin.*|\1|p" "$workflow")

if [ -z "$pinned" ]; then
  echo "no pinned ghcr.io/$repo image in $workflow" >&2
  exit 1
fi

if [ "$pinned" = "$version" ]; then
  echo "$workflow already pins $version"
  exit 0
fi

# ghcr.io wants a token even for a public image; an anonymous one will do.
token=$(curl -fsS "https://ghcr.io/token?scope=repository:$repo:pull" |
  jq -r .token)
headers=$(curl -sSI \
  -H "Authorization: Bearer $token" \
  -H 'Accept: application/vnd.oci.image.index.v1+json' \
  -H 'Accept: application/vnd.docker.distribution.manifest.list.v2+json' \
  -H 'Accept: application/vnd.oci.image.manifest.v1+json' \
  -H 'Accept: application/vnd.docker.distribution.manifest.v2+json' \
  "https://ghcr.io/v2/$repo/manifests/$version")
status=$(printf '%s\n' "$headers" | awk 'NR == 1 { print $2 }')

case $status in
200) ;;
404)
  echo "$version isn't published yet; leaving $workflow at $pinned"
  exit 0
  ;;
*)
  echo "ghcr.io answered $status for $version" >&2
  exit 1
  ;;
esac

digest=$(printf '%s\n' "$headers" | tr -d '\r' |
  awk 'tolower($1) == "docker-content-digest:" { print $2 }')

if [ -z "$digest" ]; then
  echo "ghcr.io sent no digest for $version" >&2
  exit 1
fi

sed -i "s|$pin|image: ghcr.io/$repo:$version@$digest|" "$workflow"
echo "$workflow: $pinned -> $version ($digest)"
