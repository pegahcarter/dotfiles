---
name: add-dotfile
description: Publish a new config file through the public ~/dotfiles repo. Use whenever a config file is added or created (settings, rules, unit files, tool config, or a personal skill), or when asked to track or sync a file in dotfiles.
---

# Add a config file to dotfiles

`~/dotfiles` is public, and `dotfiles-sync` copies home files into it and pushes them. Edit the home copy, never the repo copy. The `PathChanged` lines in `~/dotfiles/.config/systemd/user/dotfiles-sync.path` are the only list of synced files, and the script and the README's setup command read it. A listed file that is missing from the home directory makes every sync fail, so remove or rename entries together with their files.

1. Read the whole file and run `scan-sensitive` on it. If the scan flags it, or it holds credentials, personal details or machine-specific state, leave it out and say why. If you are unsure it is safe to publish, ask.
2. Add a `PathChanged=%h/<path>` line to `dotfiles-sync.path`. Every `PathChanged` file is published, so a file that should only trigger a sync takes `PathModified` instead.
   A personal skill also gets a relative symlink at `.agents/skills/<name>` pointing to `../../.claude/skills/<name>`, in both the home directory and the repo, so Codex loads it.
3. Add a table row to `~/dotfiles/README.md`.
4. Commit those edits on `main` and push. This repo takes no branch or PR, and must stay on `main`.
5. Give the user these to run, because the sandbox blocks them from a shell command: `systemctl --user daemon-reload`, then `systemctl --user restart dotfiles-sync.path`, then `dotfiles-sync`. The same goes for creating the symlinks in step 2.
6. Confirm the file is on GitHub.
