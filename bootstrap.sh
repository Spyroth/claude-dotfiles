#!/bin/bash
# One-time setup on a computer (Linux, or Windows through bootstrap.ps1).
#   curl -fsSL https://raw.githubusercontent.com/Spyroth/claude-dotfiles/main/bootstrap.sh | bash
# Use another repo:  ... | bash -s -- <owner>/<repo>
set -e
REPO="${1:-${DOTFILES_REPO:-Spyroth/claude-dotfiles}}"
URL="${DOTFILES_URL:-https://github.com/$REPO}"
D="$HOME/.claude/skills/dotfiles"

say() { printf '\033[1m==> %s\033[0m\n' "$*"; }
die() { printf '\033[31mError: %s\033[0m\n' "$*" >&2; exit 1; }

case "$(uname -s)" in
  Linux*) os=linux ;;
  MINGW*|MSYS*|CYGWIN*) os=windows ;;
  Darwin*) die "macOS isn't supported yet. Supported: Linux and Windows." ;;
  *) die "Unsupported system: $(uname -s). Supported: Linux and Windows." ;;
esac

if ! command -v git >/dev/null 2>&1; then
  [ "$os" = windows ] && die "git is missing. Run bootstrap.ps1 from PowerShell instead: it installs git first."
  say "Installing git (your password may be asked)"
  sudo=""; [ "$(id -u)" -ne 0 ] && sudo="sudo"
  if command -v apt-get >/dev/null; then $sudo apt-get update -qq && $sudo apt-get install -y -qq git
  elif command -v dnf >/dev/null; then $sudo dnf install -y -q git
  elif command -v pacman >/dev/null; then $sudo pacman -S --noconfirm --needed git
  elif command -v zypper >/dev/null; then $sudo zypper -n -q install git
  else die "git is missing and no known package manager was found. Install git, then run this script again."
  fi
fi

if [ -d "$D/.git" ]; then
  say "Updating $D"
  git -C "$D" pull -q --ff-only || die "Could not update $D. Fix it with git, or delete the folder and run this script again."
elif [ -e "$D" ]; then
  die "$D already exists and isn't a git repo. Move it away, then run this script again."
else
  say "Downloading $URL"
  mkdir -p "$(dirname "$D")"
  git clone -q "$URL" "$D" || die "Could not download $URL. Check the repo exists and is public."
fi

say "Installing plugins and skills"
bash "$D/install.sh"

say "Installed:"
sed 's/^/    /' "$HOME/.claude/skills/.setup-info"
command -v claude >/dev/null 2>&1 ||
  echo "Note: Claude Code isn't installed yet. Everything is ready for when it is."
say "Done. Start a new Claude Code session: it checks for changes at every start."
