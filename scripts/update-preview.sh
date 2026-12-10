# shellcheck shell=bash
# update-preview: show what a flake update would change, without changing anything.
#
# Usage: update-preview [machine]     (default: this machine)
#
# Installed as the `update-preview` command by home/common.nix, which adds the
# shebang, `set -euo pipefail`, jq and nvd on PATH, and NIXOS_CONFIG_REPO.
# (No shebang here: writeShellApplication puts its own on the first line.)
#
# What it does:
#   1. Writes an updated lock file into a temp folder. The repo's flake.lock is
#      never touched, so there is nothing to revert.
#   2. Lists which flake inputs moved, with their dates.
#   3. Builds the machine with that lock file (nothing is installed or activated).
#   4. Lists the changed packages with nvd.
# The temp folder is deleted at the end, also on errors or Ctrl+C. The built
# packages stay in the Nix store, so a real update + rebuild afterwards reuses
# them (nix-collect-garbage removes them if you never use them).
#
# Note: the build uses the repo as it is on disk, so uncommitted edits are part
# of the preview too.

repo="$NIXOS_CONFIG_REPO"
this_host="$(hostname)"
host="${1:-$this_host}"

tmp="$(mktemp -d -t update-preview.XXXXXX)"
trap 'rm -rf -- "$tmp"' EXIT

# ---------- 1. Updated lock file, in the temp folder ----------
echo "==> Looking up the newest versions of the flake inputs..."
nix flake update --flake "$repo" --output-lock-file "$tmp/flake.lock"

# ---------- 2. Which inputs moved ----------
# Compare the inputs flake.nix declares (nixpkgs, home-manager, ...) in the two
# lock files and print the ones whose revision changed:
#   name: old revision (date) -> new revision (date)
# Inside a lock file, nodes.root.inputs maps those names to internal node names
# (e.g. our nixpkgs may be stored as "nixpkgs_2"), so look them up through it.
# Inputs of inputs aren't listed; nvd shows what actually changes.
changes="$(jq -r --slurpfile new "$tmp/flake.lock" '
  .nodes as $old
  | $new[0].nodes as $newNodes
  | $newNodes.root.inputs | to_entries[]
  | select(.value | type == "string")   # skip `follows` entries (lists)
  | .key as $name
  | ($old[$old.root.inputs[$name] // ""].locked // {}) as $o
  | $newNodes[.value].locked as $n
  | select($n.rev != null and $o.rev != $n.rev)
  | "  \($name): "
    + "\(($o.rev // "(new)")[0:7]) (\($o.lastModified // 0 | strftime("%Y-%m-%d")))"
    + " -> \($n.rev[0:7]) (\($n.lastModified | strftime("%Y-%m-%d")))"
' "$repo/flake.lock")"

if [[ -z "$changes" ]]; then
  echo "All flake inputs are already up to date. Nothing to preview."
  exit 0
fi
echo
echo "Inputs that would change:"
echo "$changes"
echo

# ---------- 3. Build with the updated lock file ----------
attr="nixosConfigurations.$host.config.system.build.toplevel"
echo "==> Building '$host' with the updated inputs (nothing is installed)..."
if ! nix build "$repo#$attr" --reference-lock-file "$tmp/flake.lock" --out-link "$tmp/new"; then
  echo >&2
  echo "The build FAILED with the updated inputs. Fix this before updating for real." >&2
  exit 1
fi

# ---------- 4. Changed packages ----------
# On this machine, compare with the running system. For another machine there
# is no running system to compare with, so build it with the current lock file.
if [[ "$host" == "$this_host" ]]; then
  old=/run/current-system
else
  echo "==> Building '$host' with the current inputs, to compare against..."
  nix build "$repo#$attr" --out-link "$tmp/old"
  old="$tmp/old"
fi

echo
nvd diff "$old" "$tmp/new"
