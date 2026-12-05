# syntax=docker/dockerfile:1
#
# base: what every other image here starts from, and therefore what they share.
#
# Docker only shares layers between images that start from the same base, so
# this image is the reason the other images don't each cost their full size
# on disk. Keep it to what every repository needs: whatever only some of them
# use belongs in the image built on top of it.
#
# Builds run as the user `builder`, never as root: in CI (`container:` jobs
# use the image's user), in devcontainers (`"remoteUser": "builder"`) and with
# `devcontainer exec`. See the user block below for its UID.

# Pinned by digest; Renovate proposes new ones. The weekly rebuild installs
# the Ubuntu security updates published in between either way.
FROM ubuntu:26.04@sha256:d66b366dac61b575bee2aef07e9c26e8070096fbe84a3d4d3eb0da069b5d76db

ARG DEBIAN_FRONTEND=noninteractive

# Node.js major line from NodeSource. Their repository serves only the
# newest release of a line, so the weekly rebuild keeps it patched.
ARG NODE_MAJOR=26

# uid 1001 is the GitHub-hosted runner's user, which owns the workspace a
# `container:` job is given; with any other UID, actions/checkout could not
# write to it. Locally the devcontainer CLI changes the UID to the host
# user's (`updateRemoteUserUID`, on by default), so files in the bind-mounted
# workspace still belong to the host user.
#
# The toolchains (Android SDK, uv's Pythons) belong to the group `toolchain`
# rather than to builder's own group, because that remapping changes
# builder's primary GID too; the membership in `toolchain` survives it.
# DL3064 takes USERNAME for a credential; it is the account's name.
# hadolint ignore=DL3064
ARG USERNAME=builder
ARG USER_UID=1001
ARG USER_GID=1001
ARG TOOLCHAIN_GID=1500

ENV LANG=C.UTF-8

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# DL3008: apt packages are deliberately not pinned. The weekly rebuild is what
# brings Ubuntu's security updates; the base image's digest pins the release.
# hadolint ignore=DL3008
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        git \
        git-lfs \
        gnupg \
        jq \
        less \
        openssh-client \
        procps \
        ripgrep \
        sudo \
        unzip \
        xz-utils \
        zip \
 && install -d -m 0755 /etc/apt/keyrings \
 # GitHub CLI
 && curl --proto '=https' -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
        -o /etc/apt/keyrings/githubcli.gpg \
 && echo "deb [signed-by=/etc/apt/keyrings/githubcli.gpg] https://cli.github.com/packages stable main" \
        > /etc/apt/sources.list.d/github-cli.list \
 # Docker CLI, Buildx and Compose for docker-outside-of-docker (the host's
 # socket is mounted in); no daemon is installed.
 && curl --proto '=https' -fsSL https://download.docker.com/linux/ubuntu/gpg \
        -o /etc/apt/keyrings/docker.asc \
 && echo "deb [signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "${VERSION_CODENAME}") stable" \
        > /etc/apt/sources.list.d/docker.list \
 # Node.js
 && curl --proto '=https' -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key \
      | gpg --dearmor -o /etc/apt/keyrings/nodesource.gpg \
 && echo "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_${NODE_MAJOR}.x nodistro main" \
        > /etc/apt/sources.list.d/nodesource.list \
 && apt-get update \
 && apt-get install -y --no-install-recommends \
        docker-buildx-plugin \
        docker-ce-cli \
        docker-compose-plugin \
        gh \
        nodejs \
 && apt-get upgrade -y \
 && rm -rf /var/lib/apt/lists/*

COPY --chmod=0755 host-access.sh /usr/local/bin/host-access

# prek (https://prek.j178.dev) runs the hygiene hooks of every repository's
# .pre-commit-config.yaml, in the devcontainer as the git hook and by hand.
# A static binary from prek's own image, pinned by digest like uv in
# `python`; Renovate proposes new ones. The Ansible repositories also lock
# prek in uv.lock, whose copy in .venv comes first on their PATH.
COPY --from=ghcr.io/j178/prek:0.6.0@sha256:6d80b24dcfbe17f47e239eff22f2c3d1ad1bb25a53cb971dd74389ae49fb508b \
     /prek /usr/local/bin/prek

# The OpenSpec CLI (https://github.com/Fission-AI/OpenSpec): every repository
# keeps its requirements, decisions and development tasks under openspec/,
# worked on with the openspec-* skills in the devcontainer and checked with
# `openspec validate` in CI. Here rather than in each repository's lock file
# because most of them (the Android apps) have no npm setup to lock it in.
# It sends anonymous usage data unless told not to; nothing a build container
# should do on its own.
# renovate: datasource=npm depName=@fission-ai/openspec
ARG OPENSPEC_VERSION=2.3.0
ENV OPENSPEC_TELEMETRY=0
RUN npm install --global --no-fund --no-audit --ignore-scripts \
        "@fission-ai/openspec@${OPENSPEC_VERSION}" \
 && rm -rf /root/.npm \
 && openspec --version

# Betterleaks (https://github.com/betterleaks/betterleaks), the successor of
# gitleaks by its authors: scans a repository's history for committed
# secrets, in the devcontainer and in CI. In base because every repository
# is scanned. Checked against the release's own checksum file, so a
# corrupted or swapped download fails the build.
# renovate: datasource=github-releases depName=betterleaks/betterleaks
ARG BETTERLEAKS_VERSION=v1.10.1
RUN v="${BETTERLEAKS_VERSION#v}" \
 && base="https://github.com/betterleaks/betterleaks/releases/download/${BETTERLEAKS_VERSION}" \
 && f="betterleaks_${v}_linux_x64.tar.gz" \
 && curl --proto '=https' -fsSL -o "/tmp/${f}" "${base}/${f}" \
 && sum="$(curl --proto '=https' -fsSL "${base}/checksums.txt" | awk -v f="${f}" '$2 == f { print $1 }')" \
 && test -n "${sum}" \
 && echo "${sum}  /tmp/${f}" | sha256sum --check --quiet - \
 && tar -xzf "/tmp/${f}" -C /usr/local/bin betterleaks \
 && rm -f "/tmp/${f}" \
 && betterleaks version

# Ubuntu's image ships a user `ubuntu` with uid 1000. It goes, because the
# devcontainer CLI does not remap builder onto a UID another user has.
#
# builder may run exactly one command as root, host-access; nothing else. A
# build that needs a package installs it into the image here, not with sudo
# in a running container, or CI and the devcontainer stop being the same.
#
# The cache directories are created so that a named volume mounted on them
# starts out owned by builder (Docker copies the ownership of the image's
# directory into an empty volume), with no chown at container start.
RUN if id ubuntu >/dev/null 2>&1; then userdel --remove ubuntu; fi \
 && groupadd --gid "${TOOLCHAIN_GID}" toolchain \
 && groupadd --gid "${USER_GID}" "${USERNAME}" \
 && useradd --uid "${USER_UID}" --gid "${USER_GID}" --groups toolchain \
        --create-home --shell /bin/bash "${USERNAME}" \
 && echo "${USERNAME} ALL=(root) NOPASSWD: /usr/local/bin/host-access" > "/etc/sudoers.d/${USERNAME}" \
 && chmod 0440 "/etc/sudoers.d/${USERNAME}" \
 && install -d -o "${USERNAME}" -g "${USERNAME}" \
        "/home/${USERNAME}/.android" \
        "/home/${USERNAME}/.cache" \
        "/home/${USERNAME}/.cache/uv" \
        "/home/${USERNAME}/.config" \
        "/home/${USERNAME}/.gradle"

USER ${USERNAME}
WORKDIR /home/${USERNAME}
