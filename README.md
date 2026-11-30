# claude-dotfiles

One repo that gives you the same Claude Code setup everywhere: plugins, skills and `CLAUDE.md`, in **cloud sessions** (claude.ai/code, the Claude mobile app, `claude --cloud`) and in **local sessions** on Linux and Windows (terminal, desktop app, IDEs).

## How it works

- **`plugins.txt` lists your plugins and skills.** `install.sh` downloads each one into `~/.claude/skills/<name>/`, where Claude Code loads them automatically.
- **The repo itself is a small plugin**, installed at `~/.claude/skills/dotfiles`. On your computer, that folder is also your working copy of the repo.
- **`CLAUDE.md`:** `~/.claude/CLAUDE.md` starts with an import line, `@~/.claude/skills/dotfiles/CLAUDE.md`, so the repo's `CLAUDE.md` loads in every session. Anything else written in `~/.claude/CLAUDE.md` stays on that computer.
- **Your own skills** go in the repo's `skills/` folder. They load as `dotfiles:<name>`.
- **A check runs at the start of every session:**
  - **Cloud:** the repo and the plugins are updated from GitHub. Cloud sessions never send anything to GitHub.
  - **Local:** changes made on GitHub are pulled automatically. Then Claude goes through every difference on your computer and asks what to do with each one (see below).
- **Reload reminder:** if a plugin was added or removed, or its hooks, agents, commands or MCP servers changed, Claude asks you to run `/reload-plugins`. Skill changes load without it.

## Setup

### 1. Copy this repo

Use **Use this template** or fork it, and keep it **public**: the scripts download it without logging in. You can also use someone else's repo as is.

### 2. Local sessions (once per computer)

**Linux:**
```bash
curl -fsSL https://raw.githubusercontent.com/YOUR_USER/claude-dotfiles/main/bootstrap.sh | bash -s -- YOUR_USER/claude-dotfiles
```

**Windows (PowerShell):**

To open PowerShell, press the **Windows key**, type `PowerShell`, and click **Windows PowerShell**. Administrator rights aren't needed. Or press **Windows key + X** and choose **Terminal**, which opens PowerShell too. Copy the two lines below, right-click in the window to paste them, and press **Enter**. If Windows asks whether to allow Git or Node.js to make changes, click **Yes**: that's their installation.
```powershell
$env:DOTFILES_REPO = "YOUR_USER/claude-dotfiles"
irm https://raw.githubusercontent.com/YOUR_USER/claude-dotfiles/main/bootstrap.ps1 | iex
```

The script:
1. installs git and Node.js if they're missing: apt, dnf, pacman or zypper on Linux, which may ask for your password; winget on Windows. Some plugins' hooks run Node.js; cloud sessions already have it;
2. downloads the repo to `~/.claude/skills/dotfiles`;
3. installs the plugins and skills;
4. adds the import line at the top of `~/.claude/CLAUDE.md`, keeping what's already there.

You run it once per computer. Running it again is safe. macOS isn't supported yet: the script stops with a message.

To send local changes to GitHub, git on that computer must be able to push to your repo. On Windows, Git for Windows opens a GitHub sign-in the first time. On Linux, run `gh auth login` or set up an SSH key.

### 3. Cloud sessions (once)

At claude.ai/code, open the environment selector under the message box and choose **New environment**.
- **Network access:** Trusted. That level already includes GitHub.
- **Setup script:** paste the script below, with `YOUR_USER` replaced by your GitHub username.
- **Environment variables:** none needed. They aren't available while the setup script runs anyway.

```bash
#!/bin/bash
git clone -q --depth 1 https://github.com/YOUR_USER/claude-dotfiles ~/.claude/skills/dotfiles
bash ~/.claude/skills/dotfiles/install.sh
exit 0
```

To check it, ask Claude in a new session to run `cat ~/.claude/skills/.setup-info`. It lists what's installed, with versions.

## Day to day

- **Add or remove a plugin or skill:** edit `plugins.txt`, on GitHub or locally. Each line is `name repo branch [subfolder] [off]`:
  ```
  superpowers      obra/superpowers                   main  off
  frontend-design  anthropics/claude-plugins-official main  plugins/frontend-design
  ```
  - The subfolder is for a plugin or skill that lives inside a bigger repo.
  - A line can point to a plugin (a folder with `.claude-plugin/plugin.json`) or to a plain skill folder (with a `SKILL.md`).
- **Install a plugin turned off:** add `off` at the end of its line. To use it in a session, ask Claude to run `claude plugin enable <name>@skills-dir`, then run `/reload-plugins`.
- **Plugin updates:** sessions download the latest commit of each plugin's branch, in the cloud at every session and locally once a day. To review updates before they reach you, use a tag such as `v7.0.2` instead of `main`.

### Local changes

When something on your computer differs from GitHub, Claude asks you about each item at the start of the session:

| What Claude finds | Your options |
|---|---|
| A repo file changed, added or deleted on your computer | send it to GitHub / keep it on this computer only / take the GitHub version |
| A file changed both on your computer and on GitHub | keep your version and send it / take the GitHub version / decide later |
| A plugin installed with `/plugin` that isn't in the repo | add it to the repo / keep it on this computer only |
| A plugin that is in the repo and also installed with `/plugin` | remove the `/plugin` copy / keep both |
| A skill in `~/.claude/skills` that isn't in the repo | move it into the repo / keep it on this computer only |
| Instructions written directly in `~/.claude/CLAUDE.md` | move them to the repo's `CLAUDE.md` / keep them on this computer only |

Nothing is sent or deleted without your answer. Before sending, the repo is test-installed in a temporary folder, and nothing is sent if that fails. The commands behind these choices are in `sync.sh`, if you want to run them yourself.

## Security

Every session runs code from this repo and from every plugin it lists, so treat them as code you trust:

- **This repo:** only you and the collaborators you add can push to it. Turn on two-factor authentication on your GitHub account. For extra safety, add a branch protection rule on `main` that blocks force pushes.
- **`CLAUDE.md` is public**, like everything in the repo. Keep private instructions in `~/.claude/CLAUDE.md` on each computer, below the import line.
- **Third-party plugins:** their authors can change them at any time, and plugin hooks run commands in your sessions. Only list repos you trust, and pin tags if you want to review updates first.

## Limits

- Only public GitHub repos are supported as plugin sources.
- Each cloud session starts from the environment's saved setup, which is rebuilt about every 7 days or when you edit the setup script. Later changes arrive through the session-start check.
- On Windows, the session-start check runs in Git Bash, which Git for Windows provides.
