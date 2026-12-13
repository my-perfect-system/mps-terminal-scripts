#!/usr/bin/env bash
# Run an mps common ansible playbook via the playbook-example Justfile.
#
#   ansible-play.bash <playbook> [inventory] [ansible-playbook args…]
#
# Wraps `just <playbook> <inventory> [args…]` in the playbook-example repo
# (the per-playbook Justfile targets → scripts/run-playbook.bash): the
# playbooks in playbooks/ are common (every play targets `all`), inventories
# live in inventories/<name>/. Everything after the inventory passes through
# to ansible-playbook, e.g.:
#
#   ansible-play.bash bootstrap                    # bootstrap → home (default)
#   ansible-play.bash terminal_full srv --limit dsktest -K
#   ansible-play.bash desktop_full home --check
#
# Repo location: MPS_ANSIBLE_REPO_DIR (explicit) → first existing candidate
# under a repo base — ${MPS_REPO_BASE:-/srv/repo/github} (the bootstrap
# layout), dedicated data disks (/data/disks/*/repo/github), or ~/repo/github
# (older per-home layouts).
set -euo pipefail

REPO_DIR=""
for _base in "${MPS_REPO_BASE:-/srv/repo/github}" /data/disks/*/repo/github "${HOME}/repo/github"; do
    if [[ -d "$_base/my-perfect-system-ansible/playbook-example" ]]; then
        REPO_DIR="$_base/my-perfect-system-ansible/playbook-example"
        break
    fi
done
REPO_DIR="${MPS_ANSIBLE_REPO_DIR:-$REPO_DIR}"
unset _base

die() {
    printf 'ansible-play.bash: %s\n' "$*" >&2
    exit 1
}

usage() {
    printf 'usage: ansible-play.bash <playbook> [inventory] [ansible-playbook args…]\n\n'
    printf 'playbooks (%s):\n' "$REPO_DIR/playbooks"
    (cd "$REPO_DIR/playbooks" && find . -maxdepth 1 -name '*.yml' | sort | sed 's|^\./|  |; s|\.yml$||')
    printf '\ninventories (%s):\n' "$REPO_DIR/inventories"
    (cd "$REPO_DIR/inventories" && find . -mindepth 1 -maxdepth 1 -type d | sort | sed 's|^\./|  |')
}

[[ -d "$REPO_DIR/playbooks" ]] || die "playbook-example repo not found at $REPO_DIR — set MPS_ANSIBLE_REPO_DIR"
command -v just >/dev/null || die "just not found in PATH (install it, e.g. via odem.os.settings)"

[[ $# -ge 1 ]] || {
    usage >&2
    die "missing playbook"
}

playbook="$1"
[[ -f "$REPO_DIR/playbooks/$playbook.yml" ]] || {
    usage >&2
    die "unknown playbook '$playbook'"
}
shift

# First arg naming an inventories/ subfolder selects the inventory; anything
# else (--limit, -K, --check, …) is an ansible-playbook passthrough arg.
inventory="home"
if [[ $# -ge 1 && -d "$REPO_DIR/inventories/$1" ]]; then
    inventory="$1"
    shift
fi

cd "$REPO_DIR"
exec just "$playbook" "$inventory" "$@"