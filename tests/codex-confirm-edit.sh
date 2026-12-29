#!/usr/bin/env bash
# Tests codex-confirm-edit with a stub in place of the dialog, using the published ask lists.
. "$(dirname "$(readlink -f "$0")")/lib.bash"

hook="$src/.local/bin/codex-confirm-edit"
home="$T/home"
project="$T/project"
mkdir -p "$home/.claude" "$home/.agents" "$home/.codex" "$project/docs" "$T/system" "$T/none"
cp "$src/.claude/settings.json" "$home/.claude/"
touch "$home/.agents/AGENTS.md" "$project/CLAUDE.md"
ln -s ../.agents/AGENTS.md "$home/.codex/AGENTS.md"
ln -s CLAUDE.md "$project/notes.md"

stub "$T/stub/zenity" "echo \"\$@\" >> '$T/asked'; exit \"\$(cat '$T/answer')\""

# run ANSWER PATCH_LINE...: sets rc to the hook's exit code and asked to whether the dialog opened.
run() {
  echo "$1" > "$T/answer"; shift
  rm -f "$T/asked"
  printf '%s\n' '*** Begin Patch' "$@" '*** End Patch' |
    python3 -c 'import json,sys; print(json.dumps({"cwd": sys.argv[1], "tool_input": {"command": sys.stdin.read()}}))' "$project" |
    env -i HOME="$home" DOTFILES_SYSTEM_ROOT="$T/system" PATH="$T/stub:/usr/bin:/bin" "$hook" 2> "$T/err"
  rc=$?
  asked=no; [[ -e $T/asked ]] && asked=yes
}

run 1 '*** Update File: src/main.rs' '+see CLAUDE.md'
check "ordinary file: allowed without asking" "[ $rc -eq 0 ] && [ $asked = no ]"
run 1 '*** Update File: MY-CLAUDE.md'
check "similar name: allowed without asking" "[ $rc -eq 0 ] && [ $asked = no ]"

while IFS= read -r line; do
  run 0 "$line"
  check "yes allows: $line" "[ $rc -eq 0 ] && [ $asked = yes ]"
  run 1 "$line"
  check "no denies: $line" "[ $rc -eq 2 ] && [ $asked = yes ]"
done << 'LINES'
*** Update File: CLAUDE.md
*** Add File: docs/AGENTS.md
*** Delete File: docs/../CLAUDE.md
*** Move to: docs/CLAUDE.md
*** Update File: notes.md
*** Update File: ../home/.agents/AGENTS.md
*** Update File: ../home/.codex/AGENTS.md
*** Update File: ../home/.codex/config.toml
*** Update File: ../home/.codex/hooks.json
*** Update File: ../home/.codex/rules/default.rules
*** Update File: ../home/.claude/settings.json
*** Update File: ../home/.claude/skills/x/SKILL.md
LINES

run 1 '*** Update File: src/main.rs' '+x' '*** Update File: CLAUDE.md'
check "one protected file among several: asks" "[ $rc -eq 2 ] && [ $asked = yes ]"
run 5 '*** Update File: CLAUDE.md'
check "dialog timeout: denied" "[ $rc -eq 2 ]"

run 0 'no headers here'
check "unreadable patch: denied" "[ $rc -eq 2 ]"
echo '{' > "$home/.claude/settings.json"; run 0 '*** Update File: src/main.rs'
check "broken settings: denied" "[ $rc -eq 2 ]"
rm "$home/.claude/settings.json"; run 0 '*** Update File: src/main.rs'
check "no ask list: denied" "[ $rc -eq 2 ]"
install -D "$src/etc/claude-code/managed-settings.json" "$T/system/etc/claude-code/managed-settings.json"
run 1 '*** Update File: ../home/.codex/rules/default.rules'
check "managed list alone: asks" "[ $rc -eq 2 ] && [ $asked = yes ]"

# Without a dialog program or the hook itself, the configured command must still deny.
command=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["hooks"]["PreToolUse"][0]["hooks"][0]["command"])' "$src/.codex/hooks.json")
env -i HOME="$T/none" PATH=/usr/bin:/bin sh -c "$command" < /dev/null 2> /dev/null; rc=$?
check "missing hook script: denied" "[ $rc -eq 2 ]"
cp "$src/.claude/settings.json" "$home/.claude/"
rm "$T/stub/zenity"; ln -s "$(command -v python3)" "$T/none/python3"
printf '{"cwd": "%s", "tool_input": {"command": "*** Update File: CLAUDE.md"}}' "$project" |
  env -i HOME="$home" DOTFILES_SYSTEM_ROOT="$T/system" PATH="$T/none" "$(command -v python3)" "$hook" 2> /dev/null; rc=$?
check "missing dialog program: denied" "[ $rc -eq 2 ]"

finish
