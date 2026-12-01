#!/bin/sh
# Dependabot never updates a job's container.image, so
# .github/scripts/bump-docs-image.sh does it. The registry is faked: a curl
# stub on PATH answers for ghcr.io.
set -eu

script="$(cd "$(dirname "$0")/.." && pwd)/.github/scripts/bump-docs-image.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

old="sha256:$(printf '%064d' 1)"
new="sha256:$(printf '%064d' 2)"

mkdir "$tmp/bin"
cat >"$tmp/bin/curl" <<'STUB'
#!/bin/sh
case "$*" in
*ghcr.io/token*) echo '{"token":"anonymous"}' ;;
*application/vnd.oci.image.index.v1+json*/manifests/19.0.0)
	printf 'HTTP/2 %s \r\n' "$STUB_STATUS"
	if [ -n "$STUB_DIGEST" ]; then
		printf 'docker-content-digest: %s\r\n' "$STUB_DIGEST"
	fi
	;;
*/manifests/*) printf 'HTTP/2 404 \r\n' ;;
*) exit 2 ;;
esac
STUB
chmod +x "$tmp/bin/curl"

fail() {
  echo "FAIL: $1" >&2
  exit 1
}

# fixture <Dockerfile version> <docs.yml version>
fixture() {
  printf 'ARG LTEX_VERSION=%s\n' "$1" >"$tmp/Dockerfile"
  printf '      image: ghcr.io/alrayyes/ltex-cli-plus:%s@%s\n' "$2" "$old" >"$tmp/docs.yml"
}

# run <registry status> <registry digest>
run() {
  PATH="$tmp/bin:$PATH" STUB_STATUS="$1" STUB_DIGEST="$2" \
    "$script" "$tmp/Dockerfile" "$tmp/docs.yml" >/dev/null 2>&1
}

pinned() {
  grep -qxF "      image: ghcr.io/alrayyes/ltex-cli-plus:$1@$2" "$tmp/docs.yml"
}

fixture 19.0.0 18.7.0
run 200 "$new" || fail "a published later version must succeed"
pinned 19.0.0 "$new" || fail "a published later version must be pinned with its digest"

fixture 19.0.0 19.0.0
run 200 "$new" || fail "an up-to-date pin must succeed"
pinned 19.0.0 "$old" || fail "an up-to-date pin must be left alone"

fixture 19.0.0 18.7.0
run 404 "" || fail "an unpublished version must not fail the check"
pinned 18.7.0 "$old" || fail "an unpublished version must not be pinned"

fixture 19.0.0 18.7.0
! run 503 "" || fail "a registry error must fail"
pinned 18.7.0 "$old" || fail "a registry error must leave the pin alone"

fixture 19.0.0 18.7.0
! run 200 "" || fail "a response with no digest must fail"
pinned 18.7.0 "$old" || fail "a response with no digest must leave the pin alone"

fixture 19.0.0 18.7.0
echo 'FROM debian' >"$tmp/Dockerfile"
! run 404 "" || fail "a Dockerfile naming no version must fail"

fixture 19.0.0 18.7.0
echo '      image: debian' >"$tmp/docs.yml"
! run 200 "$new" || fail "a docs.yml with no pin to update must fail"

echo "ok: bump-docs-image.sh pins the published image"
