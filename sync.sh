#!/bin/bash
# Local sync between this computer and the GitHub repo.
#   sync.sh                 check at session start: pull GitHub changes, list local differences
#   sync.sh push PATH...    send local changes to GitHub (validated first)
#   sync.sh keep PATH...    keep local changes, never sync them
#   sync.sh discard PATH... throw local changes away, take the GitHub version
#   sync.sh force PATH...   on a conflict: keep the local version and send it to GitHub
#   sync.sh adopt NAME      move a local skill from ~/.claude/skills into the repo and push it
#   sync.sh local NAME      keep a local plugin or skill on this computer only, stop asking
#   sync.sh validate        check the repo installs cleanly
D="$(cd "$(dirname "$0")" && pwd)"
S="$HOME/.claude/skills"
LOCAL_LIST="$HOME/.claude/dotfiles-local-only.txt"
ME="bash \"$D/sync.sh\""
export GIT_TERMINAL_PROMPT=0
cd "$D" || exit 0
g() { git -c core.quotepath=off "$@"; }

managed() { grep -vE '^\s*(#|$)' "$D/plugins.txt" | tr -d '\r' | awk '{print $1}'; }
is_local_only() { grep -qxF "$1" "$LOCAL_LIST" 2>/dev/null; }

validate() {
  local tmp out ok=1 n
  for f in "$D"/*.sh; do bash -n "$f" || { echo "Syntax error in $(basename "$f")"; ok=; }; done
  grep -vE '^\s*(#|$)' "$D/plugins.txt" | tr -d '\r' | awk 'NF < 3 {print "plugins.txt: incomplete line: " $0; e=1} END {exit e}' || ok=
  [ -n "$ok" ] || return 1
  tmp=$(mktemp -d)
  out=$(HOME="$tmp" bash "$D/install.sh" 2>&1)
  for n in $(managed); do
    grep -q "^$n " "$tmp/.claude/skills/.setup-info" 2>/dev/null || { echo "Could not install: $n"; ok=; }
  done
  [ -n "$ok" ] || echo "$out" | grep WARN
  rm -rf "$tmp"
  [ -n "$ok" ]
}

publish() { # $1 = commit message; files already staged
  g diff --cached --quiet && { echo "Nothing to send."; return 0; }
  validate || { g reset -q; echo "Not sent: fix the problems above first. Your local changes are kept."; return 1; }
  local n e; n=$(g config user.name); e=$(g config user.email)
  [ -n "$n" ] || n=${USER:-${USERNAME:-dotfiles}}
  [ -n "$e" ] || e="$n@$(hostname)"
  g -c user.name="$n" -c user.email="$e" commit -q -m "$1" &&
  g -c rebase.autoStash=true pull -q --rebase >/dev/null 2>&1 &&
  g push -q && echo "Sent to GitHub." && bash "$D/install.sh" >/dev/null && return 0
  g reset -q --soft '@{u}' 2>/dev/null; g reset -q
  echo "Could not send to GitHub. Check that git can push to this repo (sign in to GitHub on this computer). Your local changes are kept."
  return 1
}

case "$1" in
  validate) validate && echo "OK: the repo installs cleanly."; exit ;;
  push)
    shift
    for p in "$@"; do g update-index --no-skip-worktree -- "$p" 2>/dev/null; done
    g add -A -- "$@" && publish "Sync from $(hostname): $*"; exit ;;
  keep)
    shift
    for p in "$@"; do
      if g ls-files --error-unmatch -- "$p" >/dev/null 2>&1; then g update-index --skip-worktree -- "$p"
      else echo "/${p%/}" >> .git/info/exclude; fi
    done
    echo "Kept on this computer only: $*"; exit ;;
  discard)
    shift
    for p in "$@"; do
      if g ls-files --error-unmatch -- "$p" >/dev/null 2>&1; then
        g update-index --no-skip-worktree -- "$p"; g checkout -q HEAD -- "$p"
      else rm -rf -- "${p:?}"; fi
    done
    echo "Restored the GitHub version of: $*"; exec bash "$D/sync.sh" ;;
  force)
    shift; tmp=$(mktemp -d)
    for p in "$@"; do
      mkdir -p "$tmp/$(dirname "$p")"
      [ -e "$p" ] && cp -a "$p" "$tmp/$p"
      g update-index --no-skip-worktree -- "$p"; g checkout -q HEAD -- "$p" 2>/dev/null
    done
    g -c rebase.autoStash=true pull -q --rebase >/dev/null 2>&1 || { echo "Could not get the GitHub version."; exit 1; }
    for p in "$@"; do rm -rf -- "${p:?}"; [ -e "$tmp/$p" ] && cp -a "$tmp/$p" "$p"; done
    rm -rf "$tmp"
    g add -A -- "$@" && publish "Sync from $(hostname), local version kept: $*"; exit ;;
  adopt)
    [ -d "$S/$2" ] || { echo "No skill folder $S/$2"; exit 1; }
    mkdir -p skills && mv "$S/$2" "skills/$2" && g add -A -- "skills/$2" &&
      publish "Add skill $2 from $(hostname)"; exit ;;
  local)
    echo "$2" >> "$LOCAL_LIST"; echo "$2 stays on this computer only."; exit ;;
esac

# ---- Session-start check ----
items=()
add() { items+=("$1"); }

g fetch -q 2>/dev/null || offline=1
up=$(g rev-parse -q --verify '@{u}' 2>/dev/null)
if [ -n "$up" ] && [ -z "$offline" ]; then
  remote=$(g diff --name-only HEAD...@{u})
  ahead=$(g rev-list --count @{u}..HEAD)
else remote=; ahead=0; fi

changed=$(g status --porcelain=v1 -uall | cut -c4- | sed 's/^"//; s/"$//')
kept=$(g ls-files -v | awk '$1 == "S" {print $2}')
conflicts=$(printf '%s\n%s\n' "$changed" "$kept" | sort -u | grep -v '^$' | grep -xFf <(echo "$remote" | grep -v '^$') 2>/dev/null)

for p in $conflicts; do
  add "CONFLICT $p — changed both here and on GitHub. Options: keep this computer's version and send it to GitHub: \`$ME force '$p'\` / take the GitHub version: \`$ME discard '$p'\` / decide later (no sync this session; GitHub changes wait): do nothing."
done

pulled=
if [ -n "$remote" ] && [ -z "$conflicts" ]; then
  if g -c rebase.autoStash=true pull -q --rebase >/dev/null 2>&1; then pulled=1
  else g rebase --abort 2>/dev/null; add "ERROR pulling from GitHub failed. Show the user \`git -C '$D' status\` and help them fix it."; fi
fi

while IFS= read -r line; do
  [ -z "$line" ] && continue
  code=${line:0:2}; p=${line:3}; p=${p#\"}; p=${p%\"}
  echo "$conflicts" | grep -qxF "$p" && continue
  case "$code" in
    "??"|A*) what="new on this computer" ;;
    *D*) what="deleted on this computer" ;;
    *) what="changed on this computer" ;;
  esac
  add "LOCAL $p — $what. Options: send to GitHub: \`$ME push '$p'\` / keep on this computer only, never sync: \`$ME keep '$p'\` / take the GitHub version instead: \`$ME discard '$p'\`."
done < <(g status --porcelain=v1 -uall)

[ "${ahead:-0}" -gt 0 ] && add "UNSENT $ahead local commit(s) not on GitHub yet. Options: send them: \`git -C '$D' push\` / leave them for now: do nothing."

# Plugins and skills installed on this computer outside the repo.
m=$(managed)
inst="$HOME/.claude/plugins/installed_plugins.json"
if [ -f "$inst" ]; then
  for id in $(grep -oE '"[A-Za-z0-9._-]+@[A-Za-z0-9._-]+"' "$inst" | tr -d '"' | sort -u); do
    n=${id%@*}
    if is_local_only "$id"; then continue
    elif echo "$m" | grep -qxF "$n"; then
      add "DUPLICATE $n is in the repo and also installed with /plugin as $id, so it loads twice. Options: remove the /plugin copy: \`claude plugin uninstall $id\` / keep both: \`$ME local $id\`."
    elif ! is_local_only "$id"; then
      add "LOCAL-PLUGIN $id was installed with /plugin on this computer and isn't in the repo. Options: add it to the repo (find its GitHub repo and folder from ~/.claude/plugins/known_marketplaces.json and the marketplace's .claude-plugin/marketplace.json, add a line to plugins.txt, run \`$ME push plugins.txt\`, then \`claude plugin uninstall $id\`) / keep it on this computer only: \`$ME local $id\`."
    fi
  done
fi
for dir in "$S"/*/; do
  n=$(basename "$dir")
  case "$n" in dotfiles|synced) continue ;; esac
  echo "$m" | grep -qxF "$n" && continue
  is_local_only "$n" && continue
  add "LOCAL-SKILL $n is in ~/.claude/skills but not in the repo. Options: move it into the repo and send it (it becomes dotfiles:$n): \`$ME adopt $n\` / keep it on this computer only: \`$ME local $n\`."
done

# Instructions written directly in ~/.claude/CLAUDE.md stay on this computer.
M="$HOME/.claude/CLAUDE.md"
extra=$(grep -vxF "@~/.claude/skills/dotfiles/CLAUDE.md" "$M" 2>/dev/null | grep -v '^\s*$')
if [ -n "$extra" ]; then
  h=$(echo "$extra" | sha256sum | cut -c1-12)
  is_local_only "claude-md:$h" || add "LOCAL-CLAUDE-MD ~/.claude/CLAUDE.md has instructions that only exist on this computer. Options: move them into the repo's CLAUDE.md (public!) and send it: move the text into '$D/CLAUDE.md', leave only the import line in ~/.claude/CLAUDE.md, then \`$ME push CLAUDE.md\` / keep them on this computer only: \`$ME local claude-md:$h\`."
fi

# Refresh plugins when the repo changed, or once a day for upstream updates.
stamp="$HOME/.claude/.dotfiles-installed"
if [ -n "$pulled" ] || [ -z "$(find "$stamp" -mmin -1440 2>/dev/null)" ]; then
  bash "$D/install.sh" --report && touch "$stamp"
fi

[ ${#items[@]} -eq 0 ] && exit 0
echo "Dotfiles sync: this computer and the GitHub repo ($D) differ."
echo "Before working on the user's request, go through each item below with the user, using AskUserQuestion with the options listed (up to 4 questions per call), then run the command for each choice and tell the user the result. Run nothing without the user's answer."
for i in "${items[@]}"; do echo "- $i"; done
exit 0
