# syntax=docker/dockerfile:1
#
# ubuntu-systemd: a bare Ubuntu 26.04 that boots systemd as PID 1, as the
# *target* of molecule scenarios. It is not a build container: nothing runs
# in it as builder, and the tools that drive it (ansible-core, molecule)
# stay in the `ansible` image and the repository's lock file.
#
# Ansible roles manage services with systemd_service, which does nothing
# useful in a container whose PID 1 is not systemd, so a plain ubuntu image
# will not do. A scenario starts it with
#
#     command: /lib/systemd/systemd
#     privileged: true
#     cgroupns_mode: host
#     volumes: [/sys/fs/cgroup:/sys/fs/cgroup:rw]
#
# The controller connects with the docker connection plugin, so the target
# needs only what modules run with: python3, python3-apt for the apt
# modules, sudo for `become`, and the D-Bus system bus that localectl,
# timedatectl and hostnamectl talk to, as on any Ubuntu server.
#
# Built on ubuntu:26.04 directly rather than on base, whose developer
# tools a test host has no use for; it still shares base's lowest layer.

# Pinned by digest, the same one as base; Renovate proposes new ones. The
# weekly rebuild installs the Ubuntu security updates published in between.
FROM ubuntu:26.04@sha256:a8417def3fc37c2d8cf513fe69ef871d415a45a27847779fae461c5047710edd

ARG DEBIAN_FRONTEND=noninteractive

ENV LANG=C.UTF-8

# DL3008: apt packages are deliberately not pinned. The weekly rebuild is what
# brings Ubuntu's security updates; the base image's digest pins the release.
#
# Then the units a container cannot run go: udev fails without /dev access
# of its own, getty would wait for a console that never comes, and
# systemd-modules-load cannot load kernel modules into the host's kernel.
# Without them the system comes up `running` rather than `degraded`, so a
# unit a role breaks stands out.
# hadolint ignore=DL3008
RUN apt-get update \
 && apt-get upgrade -y \
 && apt-get install -y --no-install-recommends \
        ca-certificates \
        dbus \
        iproute2 \
        python3 \
        python3-apt \
        sudo \
        systemd \
        systemd-sysv \
 && rm -rf /var/lib/apt/lists/* \
 && rm -f /lib/systemd/system/systemd*udev* /lib/systemd/system/getty.target \
 && ln -s /dev/null /etc/systemd/system/systemd-modules-load.service

# systemd needs these writable and its own rather than the image's layers:
# each container gets a fresh anonymous volume for them.
VOLUME ["/sys/fs/cgroup", "/tmp", "/run"]

# No USER: the image runs as root, the default. systemd has to be PID 1
# as root, and the docker connection drives the target as root; there is
# no user to switch to.
CMD ["/lib/systemd/systemd"]
