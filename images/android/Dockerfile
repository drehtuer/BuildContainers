# syntax=docker/dockerfile:1
#
# android: JDK 21 and the Android SDK, for building and unit-testing the
# Android apps. The same image builds locally (devcontainer) and in CI
# (`container:`), so a CI failure can be reproduced by running the same
# Gradle command in the devcontainer.
#
# The SDK holds every platform and build-tools version the apps currently
# compile with. A component missing here is not a dead end: the licences are
# accepted (installing writes them) and the SDK is writable for the group `toolchain`, which builder
# is in, so AGP downloads it on first use. Add it here once more than one repository needs
# it, so it is downloaded once instead of on every CI run.
#
# Gradle itself is not installed: every repository brings its wrapper.

# `base`/`android` is the bake target of that name (docker-bake.hcl), not an
# image from a registry, so it has no tag to pin.
# hadolint ignore=DL3006
FROM base

# Installing needs root; the image goes back to builder at the end.
# hadolint ignore=DL3002
USER root

ARG DEBIAN_FRONTEND=noninteractive

# Build number of the command-line tools (`android`, and the deprecated
# `sdkmanager` that wraps it). Google publishes no
# checksum next to the download, so a new build means a new SHA-256, taken
# from the downloaded zip by hand.
ARG CMDLINE_TOOLS_BUILD=16111833
ARG CMDLINE_TOOLS_SHA256=0877a1d048fe4a24efe2eff536ca4223f7adeb58648bb81909d33c446918cfa8

# What the apps compile with (compileSdk, buildToolsVersion), 2026-11:
#   37.0   NextAlarmApp, dInfinityApp     build-tools 37.0.0  NextAlarmApp
#   37.1   ShotgunApp                     build-tools 36.0.0  NextGalleryApp
#   37.2   NextGalleryApp, NextPodApp
# `android sdk` spells package ids with `/` where sdkmanager used `;`.
ARG ANDROID_PACKAGES="platform-tools \
    platforms/android-37.0 platforms/android-37.1 platforms/android-37.2 \
    build-tools/36.0.0 build-tools/37.0.0"

# GRADLE_USER_HOME is set explicitly because in a GitHub Actions `container:`
# job $HOME is /github/home while Java's user.home comes from /etc/passwd
# (/home/builder): without it, Gradle writes to /home/builder/.gradle and
# setup-gradle caches /github/home/.gradle, which Gradle never reads. It is
# also where devcontainers mount their Gradle volume.
ENV JAVA_HOME=/usr/lib/jvm/java-21-openjdk-amd64 \
    ANDROID_HOME=/opt/android-sdk \
    ANDROID_SDK_ROOT=/opt/android-sdk \
    GRADLE_USER_HOME=/home/builder/.gradle \
    JAVA_TOOL_OPTIONS=-Dfile.encoding=UTF-8
ENV PATH="${ANDROID_HOME}/cmdline-tools/latest/bin:${ANDROID_HOME}/platform-tools:${PATH}"

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# The full JDK, not -headless: AGP processes PNGs through java.awt/ImageIO,
# and NextPodApp's build needed the full package for it.
# DL3008: apt packages are deliberately not pinned. The weekly rebuild is what
# brings Ubuntu's security updates; the base image's digest pins the release.
# hadolint ignore=DL3008
RUN apt-get update \
 && apt-get install -y --no-install-recommends openjdk-21-jdk \
 && rm -rf /var/lib/apt/lists/*

# One RUN, so the group permissions are set in the same layer as the files:
# a chmod in a later layer would store the whole SDK a second time.
RUN curl --proto '=https' -fsSL -o /tmp/clt.zip \
        "https://dl.google.com/android/repository/commandlinetools-linux-${CMDLINE_TOOLS_BUILD}_latest.zip" \
 && echo "${CMDLINE_TOOLS_SHA256}  /tmp/clt.zip" | sha256sum --check --quiet - \
 && mkdir -p "${ANDROID_HOME}/cmdline-tools" \
 && unzip -q /tmp/clt.zip -d /tmp/clt \
 && mv /tmp/clt/cmdline-tools "${ANDROID_HOME}/cmdline-tools/latest" \
 && rm -rf /tmp/clt /tmp/clt.zip \
 # `android` directly, not sdkmanager: --no-metrics is an option of
 # `android` itself and sdkmanager cannot pass it. Without it every call
 # leaves `android-cli upload-metrics` running in the background, writing
 # into ~/.android while the rm below deletes it ("Directory not empty").
 # shellcheck disable=SC2086 # the package list is meant to be split
 && android --no-metrics --sdk="${ANDROID_HOME}" sdk install ${ANDROID_PACKAGES} > /dev/null \
 && android --no-metrics --sdk="${ANDROID_HOME}" sdk list \
 # `android` downloads and unpacks itself into ~/.android (341 MB for
 # root); it recreates that on demand, for whichever user runs it.
 && rm -rf /root/.android /tmp/* \
 && chgrp -R toolchain "${ANDROID_HOME}" \
 && chmod -R g+rwX "${ANDROID_HOME}" \
 && find "${ANDROID_HOME}" -type d -exec chmod g+s {} +

# The package cache of the Forgejo runners, for Gradle and Maven. Both files do
# nothing unless the runner sets ARTIFACT_KEEPER_URL (README.adoc, "Package
# cache"). In builder's home because neither tool reads a system-wide file
# without being told to. The directories first: COPY would create them with
# the files' mode, which nobody can enter.
RUN install -d -o builder -g builder /home/builder/.gradle/init.d /home/builder/.m2
COPY --chown=builder:builder --chmod=0644 artifact-keeper.init.gradle \
     /home/builder/.gradle/init.d/artifact-keeper.init.gradle
COPY --chown=builder:builder --chmod=0644 maven-settings.xml \
     /home/builder/.m2/settings.xml

USER builder
