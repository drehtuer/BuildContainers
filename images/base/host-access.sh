#!/usr/bin/env bash
# host-access: give the container user access to the host's Docker socket and
# KVM device, if they are mounted in.
#
# Both are owned by a group whose GID is the host's, which differs between
# machines, so it cannot be baked into the image. Run it from the
# devcontainer's postStartCommand:
#
#     "postStartCommand": "host-access"
#
# Afterwards the user is in the right groups for new shells. It is a no-op
# for whatever is not mounted, and safe to run on every start.
set -euo pipefail

user="${1:-$(id -un)}"

grant() {
    local path="$1" name="$2" gid group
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
    group="$(getent group "${gid}" | cut -d: -f1 || true)"
    if [ -z "${group}" ]; then
        group="${name}"
        if getent group "${group}" >/dev/null; then
            sudo groupmod --gid "${gid}" "${group}"
        else
            sudo groupadd --gid "${gid}" "${group}"
        fi
    fi
    sudo usermod --append --groups "${group}" "${user}"
    echo "host-access: ${user} is in group ${group} (${gid}) for ${path}"
}

grant /var/run/docker.sock docker-host
grant /dev/kvm kvm
