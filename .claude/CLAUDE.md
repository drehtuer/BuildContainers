# BuildContainers – working rules

Build containers shared by the devcontainers and the CI of the other repositories. Start with
[README.md](../README.md).

## Git

- Never commit to `main`. Every change goes on a branch and through a pull request; CI builds every
  image on the pull request, nothing is pushed until it is merged.
- Commit messages: imperative subject, a body explaining *why* when it is not obvious.

## Images

- `base` is in every image. Only what every repository needs goes there; anything else goes into the
  image built on it.
- Set permissions and remove caches in the same `RUN` that creates the files. A later layer stores the
  files a second time.
- A version that has a datasource gets a `# renovate: datasource=... depName=...` comment on the line
  above its `ARG`. One without (the Android command-line tools) gets its checksum pinned and a comment
  saying where it comes from.
- Removing an SDK platform, build-tools version or tool breaks the repositories that use it. Check them
  first (`compileSdk`, `buildToolsVersion`, their workflows) and say which ones in the pull request.
- `hadolint` and `shellcheck` must pass; an `ignore` gets a comment saying why.
- The [prek](https://prek.j178.dev) hygiene hooks in `.pre-commit-config.yaml` must pass too (CI:
  `.github/workflows/prek.yml`; locally `prek run --all-files`, or `prek install` for the git hook).

## Testing a change

- Build locally with `docker buildx bake <image>`, one image per call (see README: the local builder
  races when two dependent targets export at once).
- A change to `android` is tested by building at least one app in it with that app's CI command, the
  way CI runs it: as builder (uid 1001), in a fresh clone the container owns. Not in a checkout on the
  host, where the build output would end up owned by uid 1001:

  ```sh
  docker run --rm -v gradle-cache-test:/home/builder/.gradle ghcr.io/drehtuer/android:latest \
    bash -c 'git clone -q https://github.com/drehtuer/NextAlarmApp ~/app && cd ~/app &&
             ./gradlew coverageReports :app:assembleDebug :app:assembleDebugAndroidTest'
  ```

- Builds run as builder, never as root. A child image switches to `USER root` to install and ends with
  `USER builder`; what builder must write belongs to the group `toolchain`. builder's only sudo rule is
  `host-access`.

## Documentation

- The README describes what each image contains, the conventions (user, volumes, `host-access`), and
  how to use the images. A change to any of these updates it in the same commit.
