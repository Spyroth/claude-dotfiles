#!/bin/bash
# Paste this once into the cloud environment's setup script. Replace YOUR_USER.
git clone -q --depth 1 https://github.com/YOUR_USER/claude-dotfiles ~/.claude/skills/dotfiles
bash ~/.claude/skills/dotfiles/install.sh
exit 0
