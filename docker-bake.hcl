# Builds every image in one go:
#
#     docker buildx bake                # all images, loaded into local Docker
#     docker buildx bake android        # one image (and what it is built on)
#
# The images build on each other (base -> android -> android-emulator,
# base -> python -> ansible, base -> docs; ubuntu-systemd stands alone). `FROM base` in a Dockerfile is resolved to the `base`
# target of this file through `contexts`, not pulled from a registry, so a
# change to base is tested together with everything built on it, and the
# images pushed from one run share their lower layers byte for byte.

variable "REGISTRY" {
  default = "ghcr.io/drehtuer"
}

# Extra tag, set by CI to the build date (YYYY-MM-DD) so a known-good build
# can be referenced after `latest` has moved on.
variable "DATE_TAG" {
  default = ""
}

# Commit the images were built from (OCI label).
variable "REVISION" {
  default = ""
}

function "tags" {
  params = [name]
  result = compact([
    "${REGISTRY}/${name}:latest",
    DATE_TAG != "" ? "${REGISTRY}/${name}:${DATE_TAG}" : "",
  ])
}

group "default" {
  targets = ["base", "android", "android-emulator", "python", "ansible", "docs", "ubuntu-systemd"]
}

target "_common" {
  # The Android SDK's build-tools and emulator exist for x86_64 Linux only.
  platforms = ["linux/amd64"]
  labels = {
    "org.opencontainers.image.source"   = "https://github.com/drehtuer/BuildContainers"
    "org.opencontainers.image.revision" = REVISION
    "org.opencontainers.image.vendor"   = "drehtuer"
  }
}

target "base" {
  inherits = ["_common"]
  context  = "images/base"
  tags     = tags("base")
  labels = {
    "org.opencontainers.image.description" = "Ubuntu 26.04 with git, gh, Docker CLI, Node.js, prek, OpenSpec, betterleaks and the build user builder (1001)"
  }
}

target "android" {
  inherits = ["_common"]
  context  = "images/android"
  contexts = { base = "target:base" }
  tags     = tags("android")
  labels = {
    "org.opencontainers.image.description" = "base + JDK 21 + Android SDK (platforms 37.x, build-tools 36/37), for builds and CI"
  }
}

target "android-emulator" {
  inherits = ["_common"]
  context  = "images/android-emulator"
  contexts = { android = "target:android" }
  tags     = tags("android-emulator")
  labels = {
    "org.opencontainers.image.description" = "android + emulator + API 37 ATD system image, for devcontainers that run instrumented tests"
  }
}

target "python" {
  inherits = ["_common"]
  context  = "images/python"
  contexts = { base = "target:base" }
  tags     = tags("python")
  labels = {
    "org.opencontainers.image.description" = "base + uv + Python 3.14 (Ubuntu) and 3.12 (uv-managed) + build tools"
  }
}

target "ansible" {
  inherits = ["_common"]
  context  = "images/ansible"
  contexts = { python = "target:python" }
  tags     = tags("ansible")
  labels = {
    "org.opencontainers.image.description" = "python + QEMU/cloud-image tools, asciidoctor, kramdown-asciidoc, gitleaks, opengrep, osv-scanner, reviewdog, for the Ansible repositories"
  }
}

target "docs" {
  inherits = ["_common"]
  context  = "images/docs"
  contexts = { base = "target:base" }
  tags     = tags("docs")
  labels = {
    "org.opencontainers.image.description" = "base + asciidoctor and kramdown-asciidoc, for the documentation of every repository"
  }
}

# Not built on base: a test target, not a build container (see its
# Dockerfile).
target "ubuntu-systemd" {
  inherits = ["_common"]
  context  = "images/ubuntu-systemd"
  tags     = tags("ubuntu-systemd")
  labels = {
    "org.opencontainers.image.description" = "Ubuntu 26.04 booting systemd as PID 1, the target of molecule scenarios"
  }
}
