# image-build-pipeline

## Purpose

Build and publish a shared, pinned `ltex-cli-plus` image so consuming
repos' CI pulls it instead of each downloading and unpacking the 319 MB
LTeX tarball independently, and keep the pin and the repo itself current.

## Requirements

### Requirement: Shared LTeX image

The system SHALL build a Debian-based container image bundling
`ltex-cli-plus`, pinned to a specific upstream version, and publish it to
`ghcr.io/alrayyes/ltex-cli-plus`.

#### Scenario: Pull request

- **WHEN** a pull request changes the Dockerfile or its build context
- **THEN** the image builds and is smoke tested without being pushed, so a
  broken image fails the check before merge

#### Scenario: Merge to main

- **WHEN** a commit lands on `main`
- **THEN** the image builds and pushes to `ghcr.io`, tagged with the pinned
  LTeX version and `latest`, with a build-provenance attestation

#### Scenario: The built image can't check prose

- **WHEN** the built image fails on clean prose, or passes a spelling mistake
- **THEN** the build fails and nothing is pushed

### Requirement: Checkout-ready image

The system SHALL include `git` and a `node` runtime in the published image,
so a consuming repo's `container:` job can run `actions/checkout` (or its
Forgejo equivalent) with no separate package-install step.

#### Scenario: Consumer runs actions/checkout inside the image

- **WHEN** a consuming repo's CI runs `container: ghcr.io/alrayyes/ltex-cli-plus:<version>`
  and then `actions/checkout`
- **THEN** the checkout step succeeds with no prior `apt-get install` step
  for `git` or `nodejs`

### Requirement: Upstream version tracking

The system SHALL detect when the pinned LTeX version falls behind
`ltex-plus/ltex-ls-plus`'s own releases and open a pull request bumping it,
since Dependabot's `docker` ecosystem only watches the base image tag and
has no way to see an unrelated project's releases.

#### Scenario: A new upstream release exists

- **WHEN** the weekly check runs and the pinned version doesn't match the
  latest upstream release
- **THEN** a pull request opens bumping the pin, and auto-merges once its
  checks pass

### Requirement: Docs lint image tracking

The system SHALL propose moving the image `docs.yml` lints with to the
version the `Dockerfile` names, pinned by digest, once that version is
published.

#### Scenario: A later version is published

- **WHEN** the weekly check runs and `docs.yml` pins an older version than the
  published one the `Dockerfile` names
- **THEN** a pull request opens moving the pin, and waits for a manual merge

#### Scenario: The version isn't published yet

- **WHEN** the registry has no image for the version the `Dockerfile` names
- **THEN** the pin stays and the check succeeds

### Requirement: Self-releasing repo

The system SHALL release itself from Conventional Commits on `main`,
maintaining a changelog and versioned releases independent of the image's
own LTeX-version tags.

#### Scenario: A releasable commit lands

- **WHEN** a `fix:` or `feat:` commit lands on `main`
- **THEN** a release pull request opens (or updates) carrying the next
  version and changelog entry, and auto-merges once its checks pass
