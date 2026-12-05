# syntax=docker/dockerfile:1
#
# docs: base plus the documentation toolchain every repository uses, whatever
# it is written in:
#
#   - asciidoctor, to render and lint the AsciiDoc documentation, and
#     kramdown-asciidoc (`kramdoc`), to convert Markdown to AsciiDoc so it
#     goes through the same renderer (OpenSpec's specs and Claude's skills are
#     Markdown). The same versions as in `ansible`, which keeps its own copy
#     because it is built on `python`, not on this image.
#
# The OpenSpec CLI that `openspec validate` needs is in base.
#
# For the documentation jobs of every repository; the Android and Python
# repositories keep building in their own image. Not here: Antora. Its CLI
# and site generator must match, so a repository that builds a site pins
# both in its own package-lock.json (see ansible-drehtuer); Node.js is in base.

# `base` is the bake target of that name (docker-bake.hcl), not an image
# from a registry, so it has no tag to pin.
# hadolint ignore=DL3006
FROM base

# Installing needs root; the image goes back to builder at the end.
# hadolint ignore=DL3002
USER root

ARG DEBIAN_FRONTEND=noninteractive

# renovate: datasource=rubygems depName=asciidoctor
ARG ASCIIDOCTOR_VERSION=2.0.26
# renovate: datasource=rubygems depName=kramdown-asciidoc
ARG KRAMDOWN_ASCIIDOC_VERSION=2.1.1

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# DL3008: apt packages are deliberately not pinned. The weekly rebuild is what
# brings Ubuntu's security updates; the base image's digest pins the release.
# hadolint ignore=DL3008
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
        ruby \
 && rm -rf /var/lib/apt/lists/* \
 && gem install --no-document \
        "asciidoctor:${ASCIIDOCTOR_VERSION}" \
        "kramdown-asciidoc:${KRAMDOWN_ASCIIDOC_VERSION}" \
 && rm -rf /root/.local/share/gem /var/lib/gems/*/cache

USER builder
