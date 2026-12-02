# Contributing

This repo builds one thing: a container image wrapping `ltex-cli-plus`.
Changes are almost always one of:

- Bumping `ARG LTEX_VERSION` in `Dockerfile` - usually done automatically by
  `.github/workflows/check-upstream.yml`, but a manual pull request works the
  same way.
- Editing the `Dockerfile` itself.

## Testing a change locally

```sh
docker build -t ltex-cli-plus:local .
docker run --rm -v "$PWD:/work" -w /work ltex-cli-plus:local --help
./tests/smoke-test.sh ltex-cli-plus:local
```

The workflows have tests of their own:

```sh
./tests/check-upstream-test.sh
./tests/bump-docs-image-test.sh
./tests/publish-version-test.sh
```

## Opening a pull request

Every change lands through a pull request - see the repo's branch protection
for the mechanics. `.github/workflows/build.yml` builds the image on every
pull request and smoke tests it without pushing it, so a broken image fails
the check before merge.

Commit messages follow [Conventional Commits](https://www.conventionalcommits.org/):
a `fix:` for anything that changes what ships in the image (the `Dockerfile`,
the pinned `LTEX_VERSION`), `ci:` for pipeline-only changes, `chore:`/`docs:`
for everything else.

## Publishing an older version

When the latest upstream release is broken and a consumer has to stay on an earlier
one, but the image already published under that version predates a Dockerfile fix,
run the `publish a pinned version` workflow (`publish-version.yml`) with the
`version` input, for example `gh workflow run publish-version.yml -f version=18.7.0`.
It builds the current Dockerfile with that `LTEX_VERSION`, smoke tests it, and
pushes `<version>-fix1` with build provenance. It never moves the bare `<version>`
tag or `latest`, and the Dockerfile pin is unchanged, so `check-upstream.yml` is
unaffected.

## Releases

[release-please](https://github.com/googleapis/release-please) reads the
Conventional Commits on `main` and keeps a release pull request open with the
next version and changelog entry. Merging it tags the release and writes
`CHANGELOG.md`. Nobody picks a version by hand, and both that pull request
and a routine `check-upstream.yml` version bump auto-merge themselves once
their checks pass - the same standing exception any Dependabot pull request
gets.

The release job, `check-upstream.yml` and `docs-image.yml` need a
`RELEASE_TOKEN` Actions secret (a real PAT, not the default `GITHUB_TOKEN` - a
bot-authored push doesn't trigger other workflows, which would otherwise leave
their pull requests' own checks never running). `docs-image.yml` changes a
workflow file, so the token needs write access to workflows too. Without it all
three fail outright rather than silently skipping.
