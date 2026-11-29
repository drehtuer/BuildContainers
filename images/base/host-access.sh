#!/usr/bin/env bash
# host-access: give the calling user access to the host's Docker socket and
# KVM device, if they are mounted in.
#
# Both are owned by a group whose GID is the host's, which differs between
# machines, so it cannot be baked into the image. Run it from the
# devcontainer's postStartCommand:
#
#     "postStartCommand": "sudo host-access"
#
# It needs root for groupadd/usermod, and it is the only command builder may
# run with sudo. It always acts on the user who called sudo and takes no
# arguments, so that rule cannot be used to change anyone else.
#
# Afterwards the user is in the right groups for new shells. It is a no-op
# for whatever is not mounted, and safe to run on every start.
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "host-access: run it with sudo" >&2
    exit 1
fi
if [ $# -ne 0 ]; then
    echo "host-access: takes no arguments" >&2
    exit 2
fi
user="${SUDO_USER:-}"
if [ -z "${user}" ] || [ "${user}" = "root" ]; then
    echo "host-access: call it through sudo as the container user" >&2
    exit 1
fi

grant() {
    local path="$1" name="$2" gid
    [ -e "${path}" ] || return 0
    gid="$(stat -c '%g' "${path}")"
    if [ "${gid}" = "0" ]; then
        # Owned by root:root (e.g. Docker Desktop's socket). A chmod would
        # change the host's file, which is bind-mounted, and joining group
        # root hands out far more than the socket, so this is left to the
        # host.
        echo "host-access: ${path} belongs to group root; not changed" >&2
        return 0
    fi
    # Always a group of our own name, created alongside any group the image
    # already has with that GID (--non-unique), so the user never joins an
    # unrelated system group just because the host's GID happens to match.
    if getent group "${name}" >/dev/null; then
        groupmod --non-unique --gid "${gid}" "${name}"
    else
        groupadd --non-unique --gid "${gid}" "${name}"
    fi
    usermod --append --groups "${name}" "${user}"
    echo "host-access: ${user} is in group ${name} (${gid}) for ${path}"
}

grant /var/run/docker.sock docker-host
grant /dev/kvm kvm
