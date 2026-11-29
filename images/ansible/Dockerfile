# syntax=docker/dockerfile:1
#
# ansible: the python image plus what the Ansible repositories
# (ansible-drehtuer, ansible-workstation) need besides Python packages:
#
#   - QEMU and cloud-init tooling, to boot a disposable VM from a cloud image
#     and run a playbook against an empty machine (`--device=/dev/kvm` and
#     `sudo host-access` in the devcontainer). Molecule's Docker driver needs
#     nothing extra: the Docker CLI is in base.
#   - The documentation toolchain both use: asciidoctor and
#     kramdown-asciidoc (Ruby). Antora comes from each project's npm setup.
#   - gitleaks, for scanning a repository that holds a vault.
#
# Not here: ansible-core, ansible-lint, yamllint, molecule and the
# collections. Each repository pins them in its own lock file and installs
# them with `uv sync` (seconds, from the shared uv-cache volume), so a
# repository can move to a new ansible-core on its own, and Renovate keeps
# them current there.

# `python` is the bake target of that name (docker-bake.hcl), not an image
# from a registry, so it has no tag to pin.
# hadolint ignore=DL3006
FROM python

# Installing needs root; the image goes back to builder at the end.
# Installing needs root; the image goes back to builder at the end.
# hadolint ignore=DL3002
USER root

ARG DEBIAN_FRONTEND=noninteractive

# renovate: datasource=rubygems depName=asciidoctor
ARG ASCIIDOCTOR_VERSION=2.0.26
# renovate: datasource=rubygems depName=kramdown-asciidoc
ARG KRAMDOWN_ASCIIDOC_VERSION=2.1.1
# renovate: datasource=github-releases depName=gitleaks/gitleaks
ARG GITLEAKS_VERSION=v8.30.1

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# DL3008: apt packages are deliberately not pinned. The weekly rebuild is what
# brings Ubuntu's security updates; the base image's digest pins the release.
# hadolint ignore=DL3008
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
        cloud-image-utils \
        iputils-ping \
        qemu-system-x86 \
        qemu-utils \
        ruby \
        socat \
 && rm -rf /var/lib/apt/lists/* \
 && gem install --no-document \
        "asciidoctor:${ASCIIDOCTOR_VERSION}" \
        "kramdown-asciidoc:${KRAMDOWN_ASCIIDOC_VERSION}" \
 && rm -rf /root/.local/share/gem /var/lib/gems/*/cache

# The release's own checksum file, so a corrupted or swapped download fails
# the build. Ubuntu's gitleaks package is years behind upstream.
RUN v="${GITLEAKS_VERSION#v}" \
 && base="https://github.com/gitleaks/gitleaks/releases/download/${GITLEAKS_VERSION}" \
 && curl --proto '=https' -fsSL -o /tmp/gitleaks.tar.gz "${base}/gitleaks_${v}_linux_x64.tar.gz" \
 && sum="$(curl --proto '=https' -fsSL "${base}/gitleaks_${v}_checksums.txt" \
           | awk -v f="gitleaks_${v}_linux_x64.tar.gz" '$2 == f { print $1 }')" \
 && test -n "${sum}" \
 && echo "${sum}  /tmp/gitleaks.tar.gz" | sha256sum --check --quiet - \
 && tar -xzf /tmp/gitleaks.tar.gz -C /usr/local/bin gitleaks \
 && rm -f /tmp/gitleaks.tar.gz \
 && gitleaks version

USER builder
