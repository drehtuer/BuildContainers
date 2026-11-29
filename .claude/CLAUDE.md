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

## Testing a change

- Build locally with `docker buildx bake <image>`, one image per call (see README: the local builder
  races when two dependent targets export at once).
- A change to `android` is tested by building at least one app in it:
  `docker run --rm -u dev -v "$PWD":/workspace -v gradle-cache:/home/dev/.gradle -w /workspace
  ghcr.io/drehtuer/android:latest ./gradlew assembleDebug testDebugUnitTest`.

## Documentation

- The README describes what each image contains, the conventions (user, volumes, `host-access`), and
  how to use the images. A change to any of these updates it in the same commit.
