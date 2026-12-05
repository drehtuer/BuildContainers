# BuildContainers

[![Build](https://github.com/drehtuer/BuildContainers/actions/workflows/build.yml/badge.svg)](https://github.com/drehtuer/BuildContainers/actions/workflows/build.yml)
[![Renovate](https://img.shields.io/badge/renovate-enabled-brightgreen?logo=renovatebot)](renovate.json5)

Shared build containers for the devcontainers **and** the CI of the other
repositories, published to `ghcr.io/drehtuer/<image>`.

Two problems, one answer:

- **Disk space.** Every repository used to build its own devcontainer from a
  different base image, and Docker shares layers only between images with the
  same base. Five Android devcontainers were five copies of a JDK and an SDK.
  Here they share one, and the number of images grows with the number of
  *toolchains*, not with the number of repositories.
- **Reproducible CI failures.** CI runs in the same image as the
  devcontainer, so a red build can be reproduced locally by running the same
  command in the devcontainer.

## Images

```
ubuntu:26.04
└─ base               git, gh, Docker CLI + Compose, Node.js 26, prek,
   │                  OpenSpec CLI, betterleaks, user builder (uid 1001),
   │                  host-access
   ├─ android         JDK 21, Android SDK: platforms 37.0/37.1/37.2,
   │  │               build-tools 36.0.0/37.0.0, platform-tools
   │  └─ android-emulator   + emulator + system image API 37 ATD (x86_64)
   ├─ python          uv, Python 3.14 (Ubuntu's) and 3.12 (uv-managed),
   │  │               build-essential, rsync, sshpass
   │  └─ ansible      + QEMU, cloud-image-utils, socat, asciidoctor,
   │                    kramdown-asciidoc, gitleaks
   └─ docs            asciidoctor, kramdown-asciidoc (kramdoc)
```

| Image | Adds (uncompressed) | For |
| --- | --- | --- |
| `base` | 0.7 GB | starting point of the others; rarely used directly |
| `android` | 1.7 GB | building and unit-testing the Android apps; their CI |
| `android-emulator` | 3.6 GB | devcontainers that run instrumented tests on an emulator |
| `python` | 0.5 GB | the Python repositories, and their CI |
| `ansible` | 0.2 GB | the Ansible repositories: lint, molecule, test VMs, docs |
| `docs` | 50 MB | the documentation jobs of every repository: AsciiDoc |

Each image stores only what it adds; the layers below are shared. All six
together are about 6.8 GB on disk.

**Python.** `python` and `ansible` have two Pythons that need no download:
Ubuntu 26.04's own `python3` (3.14) and a uv-managed 3.12. A project picks
one with `.python-version`: the Ansible repositories use 3.14 (ansible-core
2.22 needs 3.13 or newer), the Python repositories 3.12. uv downloads any
other version on first use. The `verify` job checks both, 3.14 with
downloads switched off, so a new Ubuntu digest that changes `python3` fails
there instead of every first `uv sync` quietly fetching 3.14.

Not here, deliberately:

- **Claude Code.** It runs on the host and builds through these containers
  (see [Building from the host](#building-from-the-host)); the images hold
  only what a build needs.
- **Gradle.** Every repository brings its wrapper.
- **Project tools** such as ruff, ansible-core, ansible-lint, yamllint,
  molecule or detekt. They come from each project's lock file or build, so a
  repository moves to a new version when it is ready and Renovate updates
  them there; `uv sync` installs them from the shared `uv-cache` in seconds.
  The `ansible` image holds only what pip cannot install: QEMU for test VMs,
  the Ruby doc tools, gitleaks.

  [prek](https://prek.j178.dev) is the exception, in `base`: every repository
  runs its `.pre-commit-config.yaml` with it, and most of them (the Android
  apps, NextLetter) have no lock file it could come from. `prek install` in a
  devcontainer makes it the git hook there. The Ansible repositories lock
  their own copy in `uv.lock`, which wins on their PATH.

  The [OpenSpec](https://github.com/Fission-AI/OpenSpec) CLI is in `base`
  for the same reason: every repository tracks its requirements, decisions
  and development tasks under `openspec/` (the openspec-* skills in the
  devcontainer, `openspec validate` in CI), and the Android apps have no npm
  setup to lock it in. Its telemetry is off (`OPENSPEC_TELEMETRY=0`).

  [Betterleaks](https://github.com/betterleaks/betterleaks), the successor of
  gitleaks, is in `base` too: every repository is scanned for committed
  secrets (`betterleaks git . --redact -v`). The `ansible` image keeps
  gitleaks until the Ansible repositories have moved over.
- **FreeToken's CUDA image.** Nothing to share.

### Tags

| Tag | Meaning |
| --- | --- |
| `latest` | the newest build of `main` |
| `YYYY-MM-DD` | the build of that day (UTC), kept for going back |

Consumers pin **`latest@sha256:<digest>`**: the digest makes the build
reproducible, and Renovate proposes the next digest after each rebuild. The
digests of a build are in the summary of its workflow run.

The images are rebuilt from scratch every **Sunday night**, so Ubuntu's
security updates arrive weekly even when nothing here changed, and Renovate
offers them in every repository on Monday morning.

## Using an image

### Conventions every image follows

- **Builds never run as root.** Every image's user is **`builder`**, home
  `/home/builder`, uid **1001**: the GitHub-hosted runner's user, which owns
  the workspace of a `container:` job, so `actions/checkout` can write to it.
  Locally the devcontainer CLI changes builder's UID to the host user's
  (`updateRemoteUserUID`, on by default on Linux), so files in the workspace
  belong to you.
- **No sudo, except `sudo host-access`.** A build that needs a package gets
  it from the image, not from `apt-get` in a running container; otherwise CI
  and the devcontainer stop being the same.
- **The toolchains belong to the group `toolchain`** (gid 1500), which
  builder is in: the Android SDK and uv's Pythons are writable for it. A
  group of its own because the UID remapping also changes builder's primary
  group, and the membership in `toolchain` survives that.
- **Cache volumes.** Because every image has the same user and home,
  the repositories mount the *same* named volumes instead of one per
  repository, except for Gradle (see below). The directories exist in the
  image and belong to builder, so a new volume starts out with the right
  owner.

  | Volume | Mount point | Holds |
  | --- | --- | --- |
  | `<repo>-gradle`, one per repository | `/home/builder/.gradle` | Gradle's dependency cache, wrappers and build cache |
  | `android-user` | `/home/builder/.android` | AVDs, adb keys, the debug keystore |
  | `uv-cache` | `/home/builder/.cache/uv` | uv's package cache |

  **The Gradle cache is not shared.** When a Gradle process wants a cache
  lock that another one holds, it asks the holder to release it over UDP on
  localhost, and each container has its own localhost. Two devcontainers on
  one Gradle home therefore block each other: a build waits for the other
  container's daemon, which never hears the request, and fails after 60 s
  with "Timeout waiting to lock". Gradle does not support sharing a writable
  Gradle home between containers, so each repository mounts its own volume
  (`nextalarm-gradle`, `podsilo-gradle`, …), at the cost of downloading its
  dependencies once more. Builds inside the *same* container share
  localhost and can run in parallel.

- **`sudo host-access`** puts builder into the groups of the host's Docker
  socket and `/dev/kvm`, whichever is mounted. Their GIDs differ between
  machines, so this has to happen at start, not at build time. It takes no
  arguments and only ever changes the user who called it.
- **A missing SDK component** is downloaded by AGP on first use; it lasts
  until the container is rebuilt.

### devcontainer.json

```jsonc
{
  "name": "NextAlarm (Android)",
  "image": "ghcr.io/drehtuer/android:latest@sha256:…",
  "remoteUser": "builder",
  "mounts": [
    // This repository's own Gradle home; see "Cache volumes" above.
    "source=nextalarm-gradle,target=/home/builder/.gradle,type=volume",
    "source=android-user,target=/home/builder/.android,type=volume"
  ],
  "postStartCommand": "sudo host-access"
}
```

To move a repository from the old shared `gradle-cache` volume to its own
volume without downloading everything again, copy the old volume into the new
one while no container uses either. As root, so that `cp -a` keeps the
owner (the devcontainer's builder has your UID, not 1001):

```sh
docker run --rm --user root -v gradle-cache:/from:ro -v nextalarm-gradle:/to \
  ghcr.io/drehtuer/android:latest \
  bash -c 'cp -a /from/. /to/ && rm -rf /to/daemon'
```

Once every repository has its own volume, `docker volume rm gradle-cache`.

For an emulator use `android-emulator` and add
`"runArgs": ["--device=/dev/kvm"]`; for Docker from inside the container,
add the socket to `mounts`
(`source=/var/run/docker.sock,target=/var/run/docker.sock,type=bind`).

A repository that needs more than an image has (dInfinityApp's NDK, for
example) builds a thin image on top of it in its own `.devcontainer/Dockerfile`:

```dockerfile
FROM ghcr.io/drehtuer/android:latest@sha256:…
USER root
RUN sdkmanager --install "ndk;30.0.16248370" "cmake;4.1.2" > /dev/null \
 && rm -rf /root/.android \
 && chgrp -R toolchain "${ANDROID_HOME}" && chmod -R g+rwX "${ANDROID_HOME}"
USER builder
```

Only that layer is extra. If a second repository needs the same thing, it
belongs in an image here instead.

### GitHub Actions

```yaml
jobs:
  build:
    runs-on: ubuntu-latest
    container:
      image: ghcr.io/drehtuer/android:latest@sha256:…
    steps:
      - uses: actions/checkout@…
      - uses: gradle/actions/setup-gradle@…
      - run: ./gradlew build
```

The job runs as builder (the image's user). The runner sets
`HOME=/github/home`, but Java takes its home directory from `/etc/passwd`
(`/home/builder`), so anything keyed on Java's `user.home` lands there, not
under `$HOME`. The `android` image therefore sets
`GRADLE_USER_HOME=/home/builder/.gradle`, and `setup-gradle` caches that
path. Other caches keyed on `user.home` (Robolectric's, Maven's `~/.m2`)
need their path set the same way if they are to be cached. uv and npm go by
`$HOME` and need nothing. No `options: --user` is needed. Use the same digest as the
devcontainer, so the two cannot drift apart; Renovate updates both in one
pull request.

### Documentation jobs

The documentation is AsciiDoc, and the requirements and decisions are
[OpenSpec](https://github.com/Fission-AI/OpenSpec) under `openspec/`. The
`openspec` is in every image, so the development containers can use it too;
the `docs` image adds the AsciiDoc tools, so any repository checks both in a
job of its own, whatever image it builds in:

```yaml
jobs:
  docs:
    runs-on: ubuntu-latest
    container:
      image: ghcr.io/drehtuer/docs:latest@sha256:…
    steps:
      - uses: actions/checkout@…
      - run: openspec validate --all --strict --no-interactive
      - run: asciidoctor --failure-level WARN --out-file /dev/null README.adoc
```

`kramdoc` converts Markdown (OpenSpec's specs, Claude's skills) to AsciiDoc,
so a site renders it with the same tool as everything else. A repository
that builds a site with Antora pins `@antora/cli` and
`@antora/site-generator` in its own `package-lock.json` and runs `npm ci` in
this image, as ansible-drehtuer does.

### Building from the host

Claude Code (or anything else on the host) builds in the same container as
CI through the [devcontainer CLI](https://github.com/devcontainers/cli),
which applies the repository's `devcontainer.json`: the image, the shared
volumes and the UID remapping.

```sh
npm install -g @devcontainers/cli                # once
devcontainer up   --workspace-folder .           # start (or reuse) the container
devcontainer exec --workspace-folder . ./gradlew build
```

A plain `docker run -v "$PWD":/workspace ...` works too, but runs as uid
1001, so the build output in your checkout would belong to a user that does
not exist on the host.

## Changing an image

```sh
docker buildx bake                    # build all images, load them into Docker
docker buildx bake android            # one image and what it is built on
```

`FROM base` / `FROM android` in the Dockerfiles refer to the targets in
[docker-bake.hcl](docker-bake.hcl), not to a registry, so a change to `base`
is always built and tested together with the images on top of it. Plain
`docker build` therefore does not work here.

Locally, build an image and one that is built on it in separate `bake`
calls (`android`, then `android-emulator`). Docker's own builder can race
when it exports an image while another target is still building on it
("parent snapshot … does not exist"); CI uses a buildx builder and is not
affected.

Things to keep:

- **Set file permissions in the `RUN` that creates the files.** A `chmod` or
  `chgrp` in a later layer stores the files a second time.
- **Remove caches in the same `RUN`** (`/var/lib/apt/lists`, `/root/.android`),
  for the same reason.
- **Install as root, end as builder.** An image built on another starts with
  `USER root` and ends with `USER builder`; whatever builder must be able to
  write goes to the group `toolchain`.
- **`base` stays small.** It is in every image: something only some
  repositories use goes into the image built on it.
- **New SDK platform or build-tools?** Add it to `ANDROID_PACKAGES` when an
  app moves to it, and drop the ones no app uses anymore.

Versions: Renovate keeps the Ubuntu digest, the uv image and the workflow
actions current ([renovate.json5](renovate.json5)). The Android
command-line tools (build number + SHA-256), the SDK packages and the Node.js
major line are updated by hand; why is in the Renovate config.

## Known limits

- **One Gradle home per container.** Gradle's lock handoff does not cross
  containers (see "Cache volumes"). This is why each repository has its own
  Gradle volume. Two devcontainers of the *same* repository (two worktrees,
  say) still share one, so builds in both at the same time block each other
  as before; build in one container, or stop the other's daemon with
  `./gradlew --stop`.
- **The packages are public**, so other repositories' CI and `docker pull`
  need no login. A new image's package must be checked once after its first
  push (*Package settings → Change visibility*).
