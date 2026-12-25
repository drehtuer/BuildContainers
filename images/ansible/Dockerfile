# syntax=docker/dockerfile:1
#
# ansible: the python image plus what the Ansible repositories
# (ansible-drehtuer, ansible-workstation) need besides Python packages:
#
#   - QEMU and cloud-init tooling, to boot a disposable VM from a cloud image
#     and run a playbook against an empty machine (`--device=/dev/kvm` and
#     `sudo host-access` in the devcontainer).
#   - Podman, for molecule in CI jobs that get no engine from outside: a
#     Forgejo runner mounts no socket into a job, so the job starts
#     `podman system service` itself and points DOCKER_HOST at it. Where a
#     Docker socket is mounted, as in the devcontainers, the Docker CLI from
#     base is all molecule needs.
#   - The documentation toolchain both use: asciidoctor and
#     kramdown-asciidoc (Ruby). Antora comes from each project's npm setup.
#   - gitleaks, for scanning a repository that holds a vault.
#   - Opengrep, OSV-Scanner and reviewdog: the security checks on a pull
#     request. None of them is a Python package.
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
# renovate: datasource=github-releases depName=google/osv-scanner
ARG OSV_SCANNER_VERSION=v2.8.1
# renovate: datasource=github-releases depName=reviewdog/reviewdog
ARG REVIEWDOG_VERSION=v0.21.3
# Opengrep publishes no checksum file, so the sha256 of opengrep_linux_x86 is
# pinned here. This datasource looks it up in the new release, so Renovate
# moves both lines together.
# renovate: datasource=github-release-attachments depName=opengrep/opengrep
ARG OPENGREP_VERSION=v2.2.0
ARG OPENGREP_SHA256=c5c4eaa125fb86348107e90faedee4fb8dfcd69b02eede3d035a7dd798e73a74

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# DL3008: apt packages are deliberately not pinned. The weekly rebuild is what
# brings Ubuntu's security updates; the base image's digest pins the release.
# aardvark-dns to nftables: what Podman only recommends. Without nft no
# container gets a network, and fuse-overlayfs is its storage inside another
# container, where the kernel's overlay refuses.
# hadolint ignore=DL3008
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
        aardvark-dns \
        cloud-image-utils \
        crun \
        fuse-overlayfs \
        iputils-ping \
        netavark \
        nftables \
        podman \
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

# The scanners for pull requests. OSV-Scanner and reviewdog are checked
# against the checksum file of their release, like gitleaks above.
RUN base="https://github.com/google/osv-scanner/releases/download/${OSV_SCANNER_VERSION}" \
 && curl --proto '=https' -fsSL -o /tmp/osv-scanner "${base}/osv-scanner_linux_amd64" \
 && sum="$(curl --proto '=https' -fsSL "${base}/osv-scanner_SHA256SUMS" \
           | awk '$2 == "osv-scanner_linux_amd64" { print $1 }')" \
 && test -n "${sum}" \
 && echo "${sum}  /tmp/osv-scanner" | sha256sum --check --quiet - \
 && install -m 0755 /tmp/osv-scanner /usr/local/bin/osv-scanner \
 && rm -f /tmp/osv-scanner \
 && osv-scanner --version

RUN f="reviewdog_${REVIEWDOG_VERSION#v}_Linux_x86_64.tar.gz" \
 && base="https://github.com/reviewdog/reviewdog/releases/download/${REVIEWDOG_VERSION}" \
 && curl --proto '=https' -fsSL -o /tmp/reviewdog.tar.gz "${base}/${f}" \
 && sum="$(curl --proto '=https' -fsSL "${base}/checksums.txt" \
           | awk -v f="${f}" '$2 == f { print $1 }')" \
 && test -n "${sum}" \
 && echo "${sum}  /tmp/reviewdog.tar.gz" | sha256sum --check --quiet - \
 && tar -xzf /tmp/reviewdog.tar.gz -C /usr/local/bin reviewdog \
 && rm -f /tmp/reviewdog.tar.gz \
 && reviewdog -version

RUN base="https://github.com/opengrep/opengrep/releases/download/${OPENGREP_VERSION}" \
 && curl --proto '=https' -fsSL -o /tmp/opengrep "${base}/opengrep_linux_x86" \
 && echo "${OPENGREP_SHA256}  /tmp/opengrep" | sha256sum --check --quiet - \
 && install -m 0755 /tmp/opengrep /usr/local/bin/opengrep \
 && rm -f /tmp/opengrep

USER builder
