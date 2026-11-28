# claude-dotfiles

Bring your Claude Code plugins to **cloud sessions** (claude.ai/code, the Claude mobile app, `claude --cloud`).

Cloud sessions don't load the plugins installed on your computer, and they ignore plugins declared in a repo's `.claude/settings.json`. This repo fixes that. You list your plugins in one file, and every cloud session installs them.

## How it works

- The cloud environment's **setup script** clones this repo and runs `install.sh`.
- `install.sh` downloads every plugin in `plugins.txt` into `~/.claude/skills/<name>/`. Claude Code loads any plugin folder it finds there, so you don't need environment variables.
- This repo is itself a small plugin. Its **session-start hook** pulls the latest version of the repo and the plugins. If anything changed, Claude reminds you to run `/reload-plugins`.
- The hook only runs in cloud sessions (`CLAUDE_CODE_REMOTE=true`), never on your own computer.

## Setup

1. **Copy this repo.** Use **Use this template** or fork it. It must be **public**, because the setup script downloads it without logging in.
2. **Edit `plugins.txt`.** Add one line per plugin: `name repo branch [subfolder]`.
   ```
   superpowers      obra/superpowers                   main
   frontend-design  anthropics/claude-plugins-official main  plugins/frontend-design
   ```
   Use the subfolder when the plugin lives inside a bigger repo.
3. **Create a cloud environment.** At claude.ai/code, open the environment selector under the message box and choose **New environment**.
   - **Network access:** Trusted. That level already includes GitHub.
   - **Setup script:** paste the script below, with `YOUR_USER` replaced by your GitHub username.
   - **Environment variables:** none needed.
   ```bash
   #!/bin/bash
   git clone -q --depth 1 https://github.com/YOUR_USER/claude-dotfiles ~/.claude/skills/dotfiles
   bash ~/.claude/skills/dotfiles/install.sh
   exit 0
   ```
   You can't use an environment variable for the username, because environment variables aren't available while the setup script runs.
4. **Check it.** In a new session in that environment, ask Claude to run `cat ~/.claude/skills/.setup-info`. It lists the installed plugins and their versions.

## Day to day

- **Add or remove a plugin:** edit `plugins.txt` and push. Your next session downloads the change and Claude tells you to run `/reload-plugins`.
- **Personal instructions:** add a `CLAUDE.md` at the root of the repo. It's copied to `~/.claude/CLAUDE.md` in every session. This repo is public, so don't put anything private in it.
- **Plugin updates:** each session pulls the latest commit of every plugin's branch. To keep a plugin on a fixed version, replace `main` with a tag, e.g. `v7.0.2`.

## Limits

- Only public GitHub repos are supported as plugin sources.
- Each cloud session starts from the environment's saved setup, which is rebuilt about every 7 days or when you edit the setup script. Changes made since then arrive through the hook and need `/reload-plugins`.
