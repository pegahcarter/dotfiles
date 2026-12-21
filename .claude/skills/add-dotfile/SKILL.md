---
name: add-dotfile
description: Publish a new config file through the public ~/dotfiles repo. Use whenever a config file is added or created (settings, rules, unit files, tool config, or a personal skill), or when asked to track or sync a file in dotfiles.
---

# Add a config file to dotfiles

`~/dotfiles` is public, and `dotfiles-sync` copies home files into it and pushes them. Edit the home copy, never the repo copy. A file listed in the script but missing from the home directory makes every sync fail, so remove or rename entries together with their files.

1. Read the whole file and run `scan-sensitive` on it. If the scan flags it, or it holds credentials, personal details or machine-specific state, leave it out and say why. If you are unsure it is safe to publish, ask.
2. Add its home-relative path to `FILES` in `~/dotfiles/.local/bin/dotfiles-sync`.
3. Add a `PathChanged=%h/<path>` line to `~/dotfiles/.config/systemd/user/dotfiles-sync.path`.
   A personal skill also gets a relative symlink at `.agents/skills/<name>` pointing to `../../.claude/skills/<name>`, in both the home directory and the repo, so Codex loads it.
4. In `~/dotfiles/README.md`, add a table row and add the path to the copy command under "Set up on a machine".
5. Commit those three edits on `main` and push. This repo takes no branch or PR, and must stay on `main`.
6. Run `systemctl --user daemon-reload`, then `systemctl --user restart dotfiles-sync.path`, then `dotfiles-sync`.
7. Confirm the file is on GitHub.
