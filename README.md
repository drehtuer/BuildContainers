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
└─ base               git, gh, Docker CLI + Compose, Node.js 26, Claude Code,
   │                  user dev (uid/gid 1000), host-access
   ├─ android         JDK 21, Android SDK: platforms 37.0/37.1/37.2,
   │  │               build-tools 36.0.0/37.0.0, platform-tools
   │  └─ android-emulator   + emulator + system image API 37 ATD (x86_64)
   └─ python          uv, Python 3.12 (uv-managed), build-essential
```

| Image | Adds (uncompressed) | For |
| --- | --- | --- |
| `base` | 1.1 GB | starting point of the others; rarely used directly |
| `android` | 1.7 GB | building and unit-testing the Android apps; their CI |
| `android-emulator` | 3.6 GB | devcontainers that run instrumented tests on an emulator |
| `python` | 0.5 GB | the Python and Ansible repositories, and their CI |

Each image stores only what it adds; the layers below are shared. All four
together are about 7 GB on disk.

Not here, deliberately: Gradle (every repository has its wrapper), project
tools such as ruff, ansible or detekt (they come from each project's lock
file or build), and FreeToken's CUDA image (nothing to share).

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

- **User `dev`, uid/gid 1000, home `/home/dev`**, passwordless sudo. The
  default user is root, because GitHub Actions runs `container:` jobs as root;
  devcontainers set `"remoteUser": "dev"`.
- **Shared cache volumes.** Because every image has the same user and home,
  the repositories mount the *same* named volumes instead of one per
  repository. The directories exist in the image and belong to `dev`, so a
  new volume starts out with the right owner.

  | Volume | Mount point | Holds |
  | --- | --- | --- |
  | `gradle-cache` | `/home/dev/.gradle` | Gradle's dependency cache, wrappers and build cache |
  | `android-user` | `/home/dev/.android` | AVDs, adb keys, the debug keystore |
  | `uv-cache` | `/home/dev/.cache/uv` | uv's package cache |

- **`host-access`** puts `dev` into the groups of the host's Docker socket
  and `/dev/kvm`, whichever is mounted. Their GIDs differ between machines,
  so this has to happen at start, not at build time.
- **The Android SDK is writable** for `dev` and root. A missing component is
  downloaded by AGP on first use; it lasts until the container is rebuilt.

### devcontainer.json

```jsonc
{
  "name": "NextAlarm (Android)",
  "image": "ghcr.io/drehtuer/android:latest@sha256:…",
  "remoteUser": "dev",
  "mounts": [
    "source=gradle-cache,target=/home/dev/.gradle,type=volume",
    "source=android-user,target=/home/dev/.android,type=volume"
  ],
  "postStartCommand": "host-access"
}
```

For an emulator use `android-emulator` and add
`"runArgs": ["--device=/dev/kvm"]`; for Docker from inside the container,
add the socket to `mounts`
(`source=/var/run/docker.sock,target=/var/run/docker.sock,type=bind`).

A repository that needs more than an image has (dInfinityApp's NDK, for
example) builds a thin image on top of it in its own `.devcontainer/Dockerfile`:

```dockerfile
FROM ghcr.io/drehtuer/android:latest@sha256:…
RUN sdkmanager --install "ndk;30.0.16248370" "cmake;4.1.2" > /dev/null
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

The job runs as root with `HOME=/github/home`; `setup-gradle` caches Gradle
there as on a plain runner. Use the same digest as the devcontainer, so the
two cannot drift apart. Renovate updates both in one pull request.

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
- **Remove caches in the same `RUN`** (`/var/lib/apt/lists`, `/root/.android`,
  `npm cache`), for the same reason.
- **`base` stays small.** It is in every image: something only some
  repositories use goes into the image built on it.
- **New SDK platform or build-tools?** Add it to `ANDROID_PACKAGES` when an
  app moves to it, and drop the ones no app uses anymore.

Versions: Renovate keeps the Ubuntu digest, the uv image, Claude Code and the
workflow actions current ([renovate.json5](renovate.json5)). The Android
command-line tools (build number + SHA-256), the SDK packages and the Node.js
major line are updated by hand; why is in the Renovate config.

## Known limits

- **Gradle's lock handoff does not cross containers.** When a Gradle process
  wants a cache lock that another one holds, it asks the holder to release it
  over UDP on localhost, and each container has its own localhost. With two
  devcontainers open on the shared `gradle-cache`, an *idle* daemon in one
  can make a build in the other wait (and fail after 60 s with "Timeout
  waiting to lock"). Running `./gradlew --stop` in the other container frees
  it.
- **The packages must be public** for other repositories' CI and for pulling
  without `docker login`. A package that GitHub creates on the first push is
  private; change it once under *Package settings → Change visibility*.
