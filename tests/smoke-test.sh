#!/bin/sh
# Proves a built image still checks prose, the one thing consumers run it
# for: clean Markdown passes and a spelling mistake fails. A successful
# `docker build` shows neither.
set -eu

image=${1:?usage: smoke-test.sh IMAGE}

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# mktemp's 700 would lock out an image that runs as a non-root user.
chmod 755 "$work"

printf '{"ltex": {"language": "en-GB"}}\n' >"$work/.ltex.json"
printf '# Title\n\nThis sentence is spelled correctly.\n' >"$work/clean.md"
printf '# Title\n\nThis sentence has a speling mistake.\n' >"$work/typo.md"

# check FILE [docker run options]
check() {
	file=$1
	shift
	docker run --rm "$@" -v "$work:/work:ro" -w /work "$image" \
		--client-configuration=.ltex.json "$file"
}

status=0
output=$(check clean.md 2>&1) || status=$?
if [ "$status" -ne 0 ]; then
	printf '%s\nFAIL: clean prose exited %s, wanted 0\n' "$output" "$status" >&2
	exit 1
fi

# 3 is ltex-cli-plus's "found something". Any other non-zero code is a
# crash, which would otherwise pass for a caught mistake.
status=0
output=$(check typo.md 2>&1) || status=$?
if [ "$status" -ne 3 ] || ! printf '%s' "$output" | grep -q speling; then
	printf '%s\nFAIL: the spelling mistake exited %s, wanted 3 naming it\n' "$output" "$status" >&2
	exit 1
fi

# A consumer runs it as their own user, so nothing may depend on being root or
# on the uid that built the image. 12345 is nobody in particular.
status=0
output=$(check typo.md --user 12345:12345 2>&1) || status=$?
if [ "$status" -ne 3 ] || ! printf '%s' "$output" | grep -q speling; then
	printf '%s\nFAIL: as another user the spelling mistake exited %s, wanted 3 naming it\n' "$output" "$status" >&2
	exit 1
fi

owner=$(docker run --rm --entrypoint stat "$image" -c '%U %a' /opt)
if [ "$owner" != "root 755" ]; then
	echo "FAIL: /opt is '$owner', wanted 'root 755'" >&2
	exit 1
fi

echo "ok: $image passes clean prose and fails a spelling mistake, as root and as another user"
