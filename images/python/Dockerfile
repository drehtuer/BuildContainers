# syntax=docker/dockerfile:1
#
# python: uv and Python, for the Python repositories
# (AutomaticRecordDigitalizer, trner), and the base of the ansible image.
#
# uv installs the Python each project asks for (`requires-python`,
# `.python-version`), so one image serves all of them. Two are there without
# a download:
#   - 3.14, Ubuntu 26.04's own python3 (apt, below). The Ansible repositories
#     (ansible-drehtuer, ansible-workstation) pin it in `.python-version`:
#     ansible-core 2.22 needs 3.13 or newer.
#   - 3.12, uv-managed (PYTHON_VERSIONS), which the Python repositories use.
# Another version is downloaded by uv on first use. Project tools (ruff,
# ansible-core, molecule, ...) come from each project's own lock file, not
# from here.

# `base`/`android` is the bake target of that name (docker-bake.hcl), not an
# image from a registry, so it has no tag to pin.
# hadolint ignore=DL3006
FROM base

# Installing needs root; the image goes back to builder at the end.
# hadolint ignore=DL3002
USER root

ARG DEBIAN_FRONTEND=noninteractive

ARG PYTHON_VERSIONS="3.12"

ENV UV_PYTHON_INSTALL_DIR=/opt/uv/python \
    # The uv cache usually sits on a volume, the project on a bind mount:
    # hard links do not work across the two.
    UV_LINK_MODE=copy \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    PYTHONDONTWRITEBYTECODE=1

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# A C toolchain and headers for the sdists that have no wheel.
# DL3008: apt packages are deliberately not pinned. The weekly rebuild is what
# brings Ubuntu's security updates; the base image's digest pins the release.
# hadolint ignore=DL3008
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
        build-essential \
        libffi-dev \
        libssl-dev \
        python3 \
        python3-venv \
        # The synchronize module and password-based SSH, which Ansible
        # needs; small enough to have wherever Python is.
        rsync \
        sshpass \
 && rm -rf /var/lib/apt/lists/*

COPY --from=ghcr.io/astral-sh/uv:0.13.10@sha256:a3ea1357342c1a4bf9a0c53a3deb1b55379aefa037338d8113d5771efa01774f \
     /uv /uvx /usr/local/bin/

# Group-writable for `toolchain`, so uv can add a Python version for builder.
# hadolint ignore=SC2086
RUN uv python install ${PYTHON_VERSIONS} \
 && chgrp -R toolchain /opt/uv \
 && chmod -R g+rwX /opt/uv \
 && find /opt/uv -type d -exec chmod g+s {} +

USER builder
