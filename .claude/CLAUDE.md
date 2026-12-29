@../.agents/AGENTS.md

## Claude Code

- In the desktop app, right after creating a git worktree (yours or a subagent's), add it to the session with `request_directory`, even when you will `cd` into it or it becomes the working directory. The desktop app matches a PR's repository to the session only through the session's folders, so this has to happen before opening, binding, or turning on Auto-fix for a PR from that worktree.

- Never tell a worktree-isolated subagent to run git against another checkout. The harness limits its git to its own worktree and refuses anything else, so the agent loses time on refused commands. Export what it needs to a file, or give it a path to read, and have it run git only in its own worktree.
