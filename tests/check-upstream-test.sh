#!/bin/sh
# check-upstream.yml pushes a branch with plain `git push`, which
# authenticates with whatever actions/checkout persisted - not the step's
# GH_TOKEN. Left on the default GITHUB_TOKEN the push 403s, and only on the
# first run that finds a new release.
set -eu

workflow="$(dirname "$0")/../.github/workflows/check-upstream.yml"

# The checkout step's own lines: from its `uses:` to the next step.
checkout=$(awk '
	/^ *- / { in_step = 0 }
	/uses: actions\/checkout@/ { in_step = 1 }
	in_step
' "$workflow")

if ! printf '%s\n' "$checkout" |
	grep -qE '^ +token: \$\{\{ secrets\.RELEASE_TOKEN \}\}$'; then
	echo "FAIL: check-upstream.yml's checkout must set token to RELEASE_TOKEN" >&2
	exit 1
fi

echo "ok: check-upstream.yml pushes with RELEASE_TOKEN"
