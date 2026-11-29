# syntax=docker/dockerfile:1
#
# base: what every other image here starts from, and therefore what they share.
#
# Docker only shares layers between images that start from the same base, so
# this image is the reason the other images don't each cost their full size
# on disk. Keep it to what every repository needs: whatever only some of them
# use belongs in the image built on top of it.
#
# The default user is root, because GitHub Actions runs `container:` jobs as
# root and its workspace is not writable for anyone else. Devcontainers switch
# to `dev` with `"remoteUser": "dev"`.

# Pinned by digest; Renovate proposes new ones. The weekly rebuild installs
# the Ubuntu security updates published in between either way.
FROM ubuntu:26.04@sha256:d66b366dac61b575bee2aef07e9c26e8070096fbe84a3d4d3eb0da069b5d76db

ARG DEBIAN_FRONTEND=noninteractive

# Node.js major line from NodeSource. Their repository serves only the
# newest release of a line, so the weekly rebuild keeps it patched.
ARG NODE_MAJOR=26

# renovate: datasource=npm depName=@anthropic-ai/claude-code
ARG CLAUDE_CODE_VERSION=2.1.332

# Same name, UID and GID as on the host (uid 1000), so files written in a
# bind-mounted workspace belong to the host user, and so all images agree on
# where the shared cache volumes are mounted (/home/dev/...).
# DL3064 takes USERNAME for a credential; it is the account's name.
# hadolint ignore=DL3064
ARG USERNAME=dev
ARG USER_UID=1000
ARG USER_GID=1000

ENV LANG=C.UTF-8 \
    # The version comes from this image; an update in the container is lost
    # on the next rebuild anyway.
    DISABLE_AUTOUPDATER=1

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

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
 && rm -rf /var/lib/apt/lists/* \
 && npm install -g "@anthropic-ai/claude-code@${CLAUDE_CODE_VERSION}" \
 && npm cache clean --force

# Ubuntu's image ships a user `ubuntu` with uid 1000; it makes way for `dev`.
# The cache directories are created here so that a named volume mounted on
# them starts out owned by `dev` (Docker copies the ownership of the image's
# directory into an empty volume), with no chown in postCreateCommand.
RUN if id ubuntu >/dev/null 2>&1; then userdel --remove ubuntu; fi \
 && groupadd --gid "${USER_GID}" "${USERNAME}" \
 && useradd --uid "${USER_UID}" --gid "${USER_GID}" --create-home --shell /bin/bash "${USERNAME}" \
 && echo "${USERNAME} ALL=(ALL) NOPASSWD:ALL" > "/etc/sudoers.d/${USERNAME}" \
 && chmod 0440 "/etc/sudoers.d/${USERNAME}" \
 && install -d -o "${USERNAME}" -g "${USERNAME}" \
        "/home/${USERNAME}/.android" \
        "/home/${USERNAME}/.cache" \
        "/home/${USERNAME}/.claude" \
        "/home/${USERNAME}/.config" \
        "/home/${USERNAME}/.gradle"

COPY --chmod=0755 host-access.sh /usr/local/bin/host-access
