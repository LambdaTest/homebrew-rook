# Maintaining homebrew-rook

Notes for the people who keep this tap working. Users only need the [README](../README.md).

This repository only carries `Formula/rook.rb` and the workflows that keep it current. rook itself is released from the private pipeline and published from `LambdaTest/rook`.

## How a release reaches this tap

1. The private release pipeline publishes `@testmuai/rook` to npm, creates the `vX.Y.Z` release on `LambdaTest/rook` with one `rook-X.Y.Z-<platform>.tar.gz` per platform, and then sends a `formula-update` repository_dispatch here with the version.
2. `update-formula.yml` reads the sha256 GitHub records for each of the four macOS and Linux tarballs on that release, rewrites `version` and each platform's `url` and `sha256` in `Formula/rook.rb`, lands that on `main` through a PR, and dispatches **brew-smoke**.
3. `brew-smoke.yml` installs from the tap on arm64 and Intel macOS and on x86_64 and arm64 Linux, checks the version, and runs `brew test` and `brew style`. Dispatched on a branch, it tests that branch's formula.

The formula installs the release tarball on every platform. There are no bottles: nothing is compiled, and the tarball carries rook's own runtime.

### Approving the release PRs

Since 2 Nov 2026 the org's ruleset lets `main` change only through a PR with one approval, and nothing bypasses it. So each release opens one PR, from a `chore/rook-X.Y.Z-run-…` branch. The run prints the link and waits. Any tap admin approves it, and the run merges it and carries on. The bot is the last pusher, so the approver can be whoever cut the release.

`scripts/merge-via-pr.sh` does this. A run that waits 5½ hours without an approval gives up and leaves its PR open. Merge it, then start **brew-smoke** by hand. A re-run closes the earlier run's open PR. If `main` moves while a PR waits, the run closes the PR instead of landing it over the newer `main`.

Formula updates run one at a time and read the current `main` branch when they start. Before changing the formula, the updater refuses any pre-release version, then compares semantic versions and refuses an older release. Same-version retries are allowed. This workflow does not perform rollbacks. If `main` moves while the updater's PR waits, the PR is closed rather than merged; the updater never lands over another change.

Every workflow can also be dispatched by hand, for a re-run or a version the private pipeline never dispatched:

```bash
gh workflow run "Update Homebrew Formula" --repo LambdaTest/homebrew-rook -f version=X.Y.Z
```

> [!CAUTION]
> `update-formula.yml` finds the formula's `version` line and each platform's `url` line, with its `sha256` on the next line, by pattern. It fails unless each matches exactly once. Keep one `version` line and keep each `sha256` directly under its `url`. `brew audit` reports that `version` line as redundant with the URLs; it stays, because the private release pipeline and `brew-smoke` read the version from it.

## Tests

`scripts/test-*.sh` extract the real shell and Python bodies out of the committed workflow files and run them against copies of the formula and the stand-ins under `scripts/fixtures/`. `test-scripts.yml` runs all of them on every push and pull request. Locally:

```bash
npm ci --ignore-scripts
for t in scripts/test-*.sh; do bash "$t"; done
```

## Formula internals

- The formula has no dependencies. Each tarball holds rook's executable, in `@testmuai/rook-<platform>`, and the main package it reads.
- `def install` lays the keg out as an npm global install of `@testmuai/rook`: the main package at `libexec/lib/node_modules/@testmuai/rook`, named `@testmuai/rook`, with the executable's package nested under it. A `#!/bin/sh` launcher sets `ROOK_MAIN_PACKAGE` and execs the executable, and `rook-keg-marker.json` sits at the keg prefix.
- `rook update` relies on that path, that name and that marker to recognise a Homebrew install. After `brew upgrade` it reads the new keg at the same path to confirm the new version, and the rook doing that is the previous release. Change the layout only after every supported rook reads the new one.
