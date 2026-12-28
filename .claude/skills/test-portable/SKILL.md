---
name: test-portable
description: Run the git-quick-stats tests with other versions of bash, awk and date at once (mawk, the Alpine image with BusyBox, and bash 3.2 with BSD-like tools as on macOS). Use it after every change of the git-quick-stats script or its tests, before a commit, and to reproduce an issue from macOS, FreeBSD, Debian or Docker.
---

# Test on other systems

Run `.claude/skills/test-portable/run.sh`. It tests the working tree, including
changes that are not committed, and does not modify it.

| Environment | What it covers |
|---|---|
| `local` | `make test` on this computer |
| `mawk` | the default awk of Debian and Ubuntu |
| `alpine` | the packages of the Docker image, with BusyBox awk, sed and grep |
| `macos-like` | bash 3.2, the awk of macOS and FreeBSD, `date` without GNU options and GNU date as `gdate` |

An environment is skipped if mawk or Docker is not available. Say so in the
result; a skipped environment is not a passed one. The first run downloads the
`alpine` and `bash:3.2` images and keeps them.

## If a test fails

- It fails everywhere: it is a bug in the change, not a portability problem. The
  exception are the tests with `/bsd:` in `PATH`, they simulate BSD `date` in every
  environment.
- It fails in one environment: open the log, its path is printed. Find the
  construct in the "Portability" part of `CLAUDE.md` and replace it with one that
  works everywhere. Do not add a branch for one system unless there is no other
  way.
- Do not change the expected value to make the test pass.

## What it does not cover

`macos-like` does not have the sed, grep, sort and column of macOS. Only the
macOS job of the "Tests" workflow in GitHub Actions uses the real ones, so do not
say that a change works on macOS until that job passes.
