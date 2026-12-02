#!/bin/sh
# publish-version.yml rebuilds an older ltex-ls-plus release with the current
# Dockerfile. It must never overwrite a published tag, and it must still gate
# the push on the smoke test, which is what proves the image runs as any user.
set -eu

workflow="$(dirname "$0")/../.github/workflows/publish-version.yml"

fail() {
  echo "FAIL: publish-version.yml $1" >&2
  exit 1
}

[ -f "$workflow" ] || fail "does not exist"

grep -qE '^  workflow_dispatch:' "$workflow" || fail "must run on workflow_dispatch"
grep -qE '^ +version:' "$workflow" || fail "must take a version input"

# Dispatch only: a push or schedule trigger would publish unasked.
if grep -qE '^  (push|schedule|pull_request):' "$workflow"; then
  fail "must only run on workflow_dispatch"
fi

grep -q 'LTEX_VERSION=' "$workflow" || fail "must pass --build-arg LTEX_VERSION"
grep -qE 'ltex-cli-plus:[^ ]*-fix1' "$workflow" || fail "must push a <version>-fix1 tag"

# Neither the bare version tag nor latest may be pushed.
if grep -E 'ghcr\.io/alrayyes/ltex-cli-plus:(latest|\$\{\{ *(inputs\.version|steps\.[a-z]+\.outputs\.version) *\}\}$)' "$workflow" |
  grep -q .; then
  fail "must not push the bare version tag or latest"
fi

# The input is interpolated into a shell: it has to be validated.
grep -qE '\^\[0-9\]\+' "$workflow" || fail "must validate the version as x.y.z"

# Smoke test runs before the push step, and the push step names a digest the
# attestation uses.
smoke=$(grep -n 'tests/smoke-test.sh' "$workflow" | head -1 | cut -d: -f1)
push=$(grep -n 'push: true' "$workflow" | head -1 | cut -d: -f1)
[ -n "$smoke" ] || fail "must run tests/smoke-test.sh"
[ -n "$push" ] || fail "must push"
[ "$smoke" -lt "$push" ] || fail "must smoke test before it pushes"
grep -q 'attest-build-provenance' "$workflow" || fail "must attest build provenance"

echo "ok: publish-version.yml pushes <version>-fix1 only, behind the smoke test"
