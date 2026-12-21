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
FROM ubuntu:26.04@sha256:d66b366dac61b575bee2aef07e9c26e8070096fbe84a3d4d3eb0da069b5d76db

ARG DEBIAN_FRONTEND=noninteractive

ENV LANG=C.UTF-8

# DL3008: apt packages are deliberately not pinned. The weekly rebuild is what
# brings Ubuntu's security updates; the base image's digest pins the release.
# hadolint ignore=DL3008
RUN apt-get update \
 && apt-get upgrade -y \
 && apt-get install -y --no-install-recommends \
        systemd \
        systemd-sysv \
        dbus \
        python3 \
        python3-apt \
        sudo \
        iproute2 \
        ca-certificates \
 && rm -rf /var/lib/apt/lists/*

# Units that need hardware or a terminal a container does not have: udev
# fails without /dev access of its own, getty would wait for a console
# that never comes, and systemd-modules-load cannot load kernel modules
# into the host's kernel. Without them the system comes up `running`
# rather than `degraded`, so a unit a role breaks stands out.
RUN rm -f /lib/systemd/system/systemd*udev* /lib/systemd/system/getty.target \
 && ln -s /dev/null /etc/systemd/system/systemd-modules-load.service

# systemd needs these writable and its own rather than the image's layers:
# each container gets a fresh anonymous volume for them.
VOLUME ["/sys/fs/cgroup", "/tmp", "/run"]

# A target is driven as root by the docker connection; there is no user
# to switch to.
# hadolint ignore=DL3002
USER root

CMD ["/lib/systemd/systemd"]
