#!/bin/sh
# Deploy a branch of aburnette87/home-assistant into /config.
#
# Called by Home Assistant as shell_command.git_deploy (see
# integrations/shell_command.yaml), usually by Claude through ha-mcp:
#   service: shell_command.git_deploy
#   data: { branch: fix/home-arrival-automation }
#
# It only moves Git-tracked files. It does not check, reload or restart
# Home Assistant; do that afterwards.
#
# Exit codes: 0 deployed, 2 bad/missing branch name, 3 working tree not
# clean, other non-zero = a git command failed (see stderr).

set -eu

CONFIG_DIR=/config
branch="${1:-}"

# Run git against /config. safe.directory avoids "dubious ownership" errors
# when the core container's user differs from the user that cloned the repo.
g() {
  git -c safe.directory="$CONFIG_DIR" -C "$CONFIG_DIR" "$@"
}

# Allow only ordinary branch names: letters, digits, . _ / -
case "$branch" in
  "" | -* | *..* | *[!A-Za-z0-9._/-]*)
    echo "ERROR: invalid or missing branch name: '$branch'" >&2
    exit 2
    ;;
esac

# Refuse to deploy over local edits made on Home Assistant itself.
dirty="$(g status --porcelain)"
if [ -n "$dirty" ]; then
  echo "ERROR: /config has uncommitted changes; not switching branches:" >&2
  echo "$dirty" >&2
  exit 3
fi

echo "Before: $(g rev-parse --abbrev-ref HEAD) @ $(g rev-parse --short HEAD)"

g fetch origin --prune
# For a branch not yet checked out here, git switch creates it tracking origin/<branch>.
g switch "$branch"
g pull --ff-only

echo "After:  $(g rev-parse --abbrev-ref HEAD) @ $(g rev-parse --short HEAD)"
g log -1 --format='Commit: %h %s (%an, %cr)'
