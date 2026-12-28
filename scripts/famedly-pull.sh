# shellcheck shell=bash
# famedly-pull: pull every git repo in ~/famedly and print what came in.
#
# Usage: famedly-pull [folder]     (default: ~/famedly)
#
# Installed as the `famedly-pull` command on the work laptop by
# home/hosts/work.nix, which adds the shebang and `set -euo pipefail`.
# (No shebang here: writeShellApplication puts its own on the first line.)
#
# For each folder directly inside it:
#   - not a git repo: skipped quietly (only counted at the end)
#   - no branch checked out, or no upstream branch: skipped, with the reason
#   - local changes (including new untracked files): skipped, nothing touched
#   - otherwise `git pull --ff-only`: only moves the branch forward to the
#     remote. Never merges or rebases; if the branch has diverged from the
#     remote it fails and says so, and you sort that repo out by hand.
# Each repo stays on the branch it's on; nothing switches branches.
# Exit code is 1 if any pull failed, so it can be used in other scripts.

root="${1:-$HOME/famedly}"
show_commits=5   # commit titles to list per repo; the rest are counted

# Never stop to ask for a username/password (e.g. an expired gh login):
# that repo fails with an error and the loop carries on.
export GIT_TERMINAL_PROMPT=0

updated=0 current=0 skipped=0 failed=0 not_repos=0

for dir in "$root"/*/; do
  dir="${dir%/}"
  name="$(basename "$dir")"
  g() { git -C "$dir" "$@"; }

  # Only folders that are the top of their own repo
  if ! top="$(g rev-parse --show-toplevel 2>/dev/null)" || [[ "$top" != "$(realpath "$dir")" ]]; then
    not_repos=$((not_repos + 1))
    continue
  fi

  # Show the branch next to the name unless it's the usual main/master
  if ! branch="$(g symbolic-ref --short -q HEAD)"; then
    printf '%-32s SKIPPED: no branch checked out (detached HEAD)\n' "$name"
    skipped=$((skipped + 1))
    continue
  fi
  label="$name"
  [[ "$branch" == main || "$branch" == master ]] || label="$name ($branch)"

  if ! upstream="$(g rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null)"; then
    printf '%-32s SKIPPED: branch %s has no upstream to pull from\n' "$label" "$branch"
    skipped=$((skipped + 1))
    continue
  fi

  changes="$(g status --porcelain | wc -l)"
  if ((changes > 0)); then
    printf '%-32s SKIPPED: %s local change(s), commit or stash them first\n' "$label" "$changes"
    skipped=$((skipped + 1))
    continue
  fi

  before="$(g rev-parse HEAD)"
  if ! error="$(g pull --ff-only --quiet 2>&1)"; then
    # The pull fetched first, so we can tell whether both sides moved on
    if counts="$(g rev-list --left-right --count "HEAD...$upstream" 2>/dev/null)" \
      && read -r mine theirs <<<"$counts" && ((mine > 0 && theirs > 0)); then
      printf '%-32s FAILED: diverged from %s (%s local, %s new remote commits)\n' \
        "$label" "$upstream" "$mine" "$theirs"
    else
      printf '%-32s FAILED: %s\n' "$label" "$(head -n 1 <<<"$error")"
    fi
    failed=$((failed + 1))
    continue
  fi

  # Local commits that aren't on the remote yet (they don't block a pull)
  unpushed="$(g rev-list --count "$upstream..HEAD")"
  note=""
  ((unpushed == 0)) || note=" ($unpushed local commit(s) not pushed)"

  if [[ "$(g rev-parse HEAD)" == "$before" ]]; then
    printf '%-32s up to date%s\n' "$label" "$note"
    current=$((current + 1))
    continue
  fi

  new="$(g rev-list --count "$before..HEAD")"
  stat="$(g diff --shortstat "$before" HEAD | sed 's/^ *//')"
  printf '%-32s %s new commit(s) · %s%s\n' "$label" "$new" "$stat" "$note"
  g log --no-decorate --format='    %h %s' -n "$show_commits" "$before..HEAD"
  ((new <= show_commits)) || printf '    … and %s more\n' "$((new - show_commits))"
  updated=$((updated + 1))
done

echo
printf 'Done: %s updated, %s up to date, %s skipped, %s failed' "$updated" "$current" "$skipped" "$failed"
((not_repos == 0)) || printf ' (%s folder(s) not git repos)' "$not_repos"
echo

((failed == 0))
