# syntax=docker/dockerfile:1
#
# android-emulator: the android image plus the emulator and one system image,
# for the repositories that run instrumented tests on an emulator inside the
# devcontainer (needs `--device=/dev/kvm` and `sudo host-access`).
#
# A separate image because the emulator and its system image are about as big
# as the whole SDK, and CI does not need them: CI builds with `android`, which
# is exactly the layers this image starts from, so the toolchain is the same.

# `base`/`android` is the bake target of that name (docker-bake.hcl), not an
# image from a registry, so it has no tag to pin.
# hadolint ignore=DL3006
FROM android

# Installing needs root; the image goes back to builder at the end.
# hadolint ignore=DL3002
USER root

ARG DEBIAN_FRONTEND=noninteractive

# The automated-test (ATD) image: no Play Store, no launcher, made to run
# headless. Its API level is the one the apps target.
ARG SYSTEM_IMAGE="system-images/android-37.0/google_atd/x86_64"

ENV PATH="${ANDROID_HOME}/emulator:${PATH}"

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# The emulator's runtime libraries; it runs headless (-no-window), so no X
# server is needed, only the libraries it links against.
# DL3008: apt packages are deliberately not pinned. The weekly rebuild is what
# brings Ubuntu's security updates; the base image's digest pins the release.
# hadolint ignore=DL3008
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
        cpu-checker \
        libasound2t64 \
        libdrm2 \
        libegl1 \
        libgbm1 \
        libnss3 \
        libpulse0 \
        libxcomposite1 \
        libxcursor1 \
        libxdamage1 \
        libxi6 \
        libxkbfile1 \
        libxrandr2 \
        libxtst6 \
 && rm -rf /var/lib/apt/lists/* \
 # --no-metrics: see the android image, the same race with the rm below.
 && android --no-metrics --sdk="${ANDROID_HOME}" sdk install emulator "${SYSTEM_IMAGE}" > /dev/null \
 && android --no-metrics --sdk="${ANDROID_HOME}" sdk list \
 && rm -rf /root/.android /tmp/* \
 && chgrp -R toolchain "${ANDROID_HOME}/emulator" "${ANDROID_HOME}/system-images" \
 && chmod -R g+rwX "${ANDROID_HOME}/emulator" "${ANDROID_HOME}/system-images"

USER builder
