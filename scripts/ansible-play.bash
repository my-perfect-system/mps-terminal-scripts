#!/usr/bin/env bash
# Run an mps common ansible playbook via the playbook-example Justfile.
#
#   ansible-play.bash [inventory] <playbook> [ansible-playbook args…]
#
# Wraps `just <playbook> <inventory> [args…]` in the playbook-example repo
# (the per-playbook Justfile targets → scripts/run-playbook.bash): the
# playbooks in playbooks/ are common (every play targets `all`), inventories
# live in inventories/<name>/. The INVENTORY comes FIRST, then the playbook
# name; everything after passes through to ansible-playbook, e.g.:
#
#   ansible-play.bash bootstrap                    # bootstrap → home (default)
#   ansible-play.bash srv terminal_full --limit dsktest -K
#   ansible-play.bash home desktop_full --check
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
    printf 'usage: ansible-play.bash [inventory] <playbook> [ansible-playbook args…]\n\n'
    printf 'playbooks (%s):\n' "$REPO_DIR/playbooks"
    (cd "$REPO_DIR/playbooks" && find . -maxdepth 1 -name '*.yml' | sort | sed 's|^\./|  |; s|\.yml$||')
    printf '\ninventories (%s):\n' "$REPO_DIR/inventories"
    (cd "$REPO_DIR/inventories" && find . -mindepth 1 -maxdepth 1 -type d | sort | sed 's|^\./|  |')
}

[[ -d "$REPO_DIR/playbooks" ]] || die "playbook-example repo not found at $REPO_DIR — set MPS_ANSIBLE_REPO_DIR"
command -v just >/dev/null || die "just not found in PATH (install it, e.g. via odem.os.settings)"

# Inventory FIRST, then the playbook name (MPS_ANSIBLE_INVENTORY overrides
# the default). A leading arg naming an inventories/ subfolder selects the
# inventory; a leading playbook name selects the default inventory instead.
inventory="${MPS_ANSIBLE_INVENTORY:-home}"
if [[ $# -ge 1 && -d "$REPO_DIR/inventories/$1" ]]; then
    inventory="$1"
    shift
fi

[[ $# -ge 1 ]] || {
    usage >&2
    die "missing playbook (inventory '$inventory')"
}

playbook="$1"
[[ -f "$REPO_DIR/playbooks/$playbook.yml" ]] || {
    usage >&2
    die "unknown playbook '$playbook'"
}
shift

cd "$REPO_DIR"
exec just "$playbook" "$inventory" "$@"