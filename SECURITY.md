# Security policy

BuildContainers is a personal project, maintained by one person in their own
time. It builds the container images that the devcontainers and the CI of the
other repositories run in, published to `ghcr.io/drehtuer/<image>`. This file
says how to report a vulnerability, what counts as one here, and what to
expect back.

## Reporting a vulnerability

**Please do not open a public issue for a vulnerability.** A public issue is a
disclosure, whatever its title.

Use GitHub's private vulnerability reporting:
[report a vulnerability](https://github.com/drehtuer/BuildContainers/security/advisories/new).
It keeps the report private until there is a fix, and the report, the fix and
the advisory stay in one place.

What helps most:

- What an attacker gains, and under which conditions.
- The image and its digest (`ghcr.io/drehtuer/<image>@sha256:…`), or the
  commit, it was found in.
- The steps to reproduce it: the `docker run` command or the workflow, and
  whether it ran as `builder` or as root.

## Scope

In scope, because it is decided here:

- **The images' privileges.** Builds run as `builder` (uid 1001), whose only
  sudo rule is `sudo host-access`. Anything that gets `builder` further than
  that, through `host-access`, the sudoers file or a file left writable by
  the wrong user or group, is a vulnerability.
- **What goes into the images.** Base image, tool and package versions,
  apt repositories and their keys, and the checksums downloads are verified
  against (the Android command-line tools, gitleaks, betterleaks, Opengrep,
  OSV-Scanner, reviewdog). A
  download that is not verified, or a pin that does not pin, is in scope.
- **Secrets in the images or their layers**, and in this repository's
  history.
- **The workflows** in `.github/workflows/`: their permissions, the tokens
  they hold, and what a pull request can make them do.

Not in scope, or not here:

- **Vulnerabilities in Ubuntu, Node.js, the JDK, the Android SDK or another
  tool in the images.** Report those upstream. The images are rebuilt from
  scratch every week, so a fixed package arrives with the next rebuild; if an
  image keeps an old, vulnerable version after that, that is in scope.
- **Access to the host through what the user mounts in.** A container that is
  given the host's Docker socket can control the host; that is what mounting
  it is for, and `host-access` only makes it usable. The same goes for
  `/dev/kvm`.
- **The repositories that use the images**, and their own lock files. Report
  those in the repository concerned.

## What to expect

- A first reply within about **7 days**. This is a hobby project, so that is
  an honest estimate rather than a service level; if you have heard nothing,
  say so on the same report.
- A fix as soon as possible for anything exploitable, and coordinated
  disclosure: please allow 90 days, or until fixed images are published,
  whichever comes first.
- Credit in the advisory, unless you prefer not to be named.

## Supported versions

Only `latest`, the newest build of `main`. A fix is published as a new
`latest` (and that day's date tag); older date tags are kept for going back,
not patched. Consumers get the fix when they move to the new digest, which
Renovate proposes in each repository.
