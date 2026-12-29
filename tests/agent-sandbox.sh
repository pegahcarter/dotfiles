#!/usr/bin/env bash
# Tests agent-sandbox with the real bwrap and a throwaway HOME.
. "$(dirname "$(readlink -f "$0")")/lib.bash"
command -v bwrap > /dev/null || { echo "bwrap is required" >&2; exit 2; }

export HOME="$T/home" GIT_CONFIG_NOSYSTEM=1 GH_TOKEN=FAKEVALUE
sandbox="$src/.local/bin/agent-sandbox"
eval "$(sed -n '/^READONLY=(/,/^)/p' "$sandbox")"
run() { out=$("$sandbox" "$1" 2>&1); rc=$?; }

for p in "${READONLY[@]}"; do
  case $p in
    *.md | *.json | *.toml | *bashrc | *aliases | *gitconfig | *gitconfig.local | *.profile | *.git/config)
      mkdir -p "$(dirname "$HOME/$p")"; echo original > "$HOME/$p" ;;
    *) mkdir -p "$HOME/$p"; echo original > "$HOME/$p/file" ;;
  esac
done

for p in "${READONLY[@]}"; do
  target=$p; [[ -d $HOME/$p ]] && target=$p/file
  run "echo changed > ~/'$target'"
  check "read-only: $p" "[ $rc -ne 0 ] && grep -qx original '$HOME/$target'"
done

# uncovered PATH...: prints each home path on the ask list that is outside every PATH.
uncovered() {
  python3 - "$src/.claude/settings.json" "$@" << 'EOF'
import json, sys
for rule in json.load(open(sys.argv[1]))["permissions"]["ask"]:
    # Mounts need a fixed path, so the //** rules for files in any project have no equivalent.
    if rule.startswith("Edit(") and not rule.startswith("Edit(//**"):
        path = rule[7:-1].removesuffix("/**")
        # A file that does not exist cannot be mounted, and only AGENTS.md exists.
        path = path.replace("AGENTS*.md", "AGENTS.md")
        if not any(path == d or path.startswith(d + "/") for d in sys.argv[2:]):
            print(path)
EOF
}
missing=$(uncovered "${READONLY[@]}") || missing=error
check "Claude Code: covers every home path on the ask list${missing:+ (not: $missing)}" "[ -z '$missing' ]"
mapfile -t codex < <(sed -n 's|^"~/\(.*\)" = "read"$|\1|p' "$src/etc/codex/requirements.toml")
missing=$(uncovered "${codex[@]}") || missing=error
check "Codex: covers every home path on the ask list${missing:+ (not: $missing)}" "[ -z '$missing' ]"

for d in .agents .claude .codex .config dotfiles; do
  run "mv ~/$d ~/$d.moved"
  check "cannot swap by renaming: $d" "[ $rc -ne 0 ] && [ -d '$HOME/$d' ]"
done
run "kill -0 $$"
check "cannot signal programs outside" "[ $rc -ne 0 ]"
run 'ls -A /run/user'
check "systemd and desktop sockets hidden" "[ $rc -eq 0 ] && [ -z '$out' ]"
run 'echo "$DBUS_SESSION_BUS_ADDRESS"'
check "bus address is the filter" "[ '$out' = 'unix:path=$HOME/.cache/agent-bus/bus' ]"
run 'echo "${GH_TOKEN-unset}"'
check "token variable removed" "[ '$out' = unset ]"
run 'exit 7'
check "exit code passed through" "[ $rc -eq 7 ]"

# Ordinary git work, which Claude Code's own sandbox breaks.
rm "$HOME/.gitconfig" "$HOME/.gitconfig.local"
run 'mkdir ~/repo && cd ~/repo && git init -q -b main && git config user.name t && git config user.email t@t && echo a > a &&
  git add -A && git commit -qm one && git branch -m trunk && git worktree add -q ../tree -b side &&
  git worktree remove ../tree && [ -z "$(git status --porcelain)" ]'
check "git: config, add -A, commit, rename, worktree, clean status" "[ $rc -eq 0 ]"

stub "$T/stub/1password-mcp" 'echo "$DBUS_SESSION_BUS_ADDRESS"'
export PATH="$T/stub:$PATH" DBUS_SESSION_BUS_ADDRESS=desktop
run 1password-mcp
check "1Password server runs outside" "[ '$out' = desktop ]"
run '1password-mcp; echo changed > ~/.agents/file'
check "a longer line naming it stays inside" "[ $rc -ne 0 ] && grep -qx original '$HOME/.agents/file'"

finish
