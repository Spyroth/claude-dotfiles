#!/bin/bash
# Installs every plugin or skill in plugins.txt into ~/.claude/skills/<name>,
# and makes ~/.claude/CLAUDE.md import this repo's CLAUDE.md.
# "off" on a line installs a plugin disabled (enable: claude plugin enable <name>@skills-dir).
# --pull:   update this repo first, then report (cloud session-start hook).
# --report: tell Claude to ask for /reload-plugins when a change needs it.
D="$(cd "$(dirname "$0")" && pwd)"
S="$HOME/.claude/skills"
F="$S/.fingerprint"
mkdir -p "$S"
old=$(cat "$F" 2>/dev/null)
if [ "$1" = "--pull" ]; then
  before=$(sha256sum "$0")
  GIT_TERMINAL_PROMPT=0 git -C "$D" pull -q --ff-only
  # This script changed: run the new version instead of the old one.
  [ "$before" != "$(sha256sum "$0")" ] && exec bash "$0" --pulled
fi
case "$1" in --pull|--pulled|--report) report=1 ;; esac

# Skill text reloads live. Only these plugin parts need /reload-plugins.
parts() {
  [ -f "$1/.claude-plugin/plugin.json" ] || { echo "skill -"; return; }
  echo "plugin $(cd "$1" && find .claude-plugin hooks agents commands output-styles .mcp.json \
    -type f 2>/dev/null | sort | xargs -r sha256sum | sha256sum | cut -c1-12)"
}

fetch() {
  local name=$1 repo=$2 ref=$3 sub= off= tmp sha t
  for t in $4; do [ "$t" = off ] && off=1 || sub=$t; done
  tmp=$(mktemp -d)
  if [ -z "$sub" ]; then
    git clone -q --depth 1 -b "$ref" "https://github.com/$repo" "$tmp/p" &&
    sha=$(git -C "$tmp/p" rev-parse --short HEAD)
  else
    git clone -q --depth 1 -b "$ref" --filter=blob:none --sparse "https://github.com/$repo" "$tmp/r" &&
    git -C "$tmp/r" sparse-checkout set "$sub" &&
    sha=$(git -C "$tmp/r" rev-parse --short HEAD) &&
    mv "$tmp/r/$sub" "$tmp/p"
  fi && { [ -z "$off" ] || [ ! -f "$tmp/p/.claude-plugin/plugin.json" ] ||
    sed -i '0,/{/s//{\n  "defaultEnabled": false,/' "$tmp/p/.claude-plugin/plugin.json"; } &&
    rm -rf "$S/$name" && mv "$tmp/p" "$S/$name" &&
    echo "$name $sha $(parts "$S/$name")" > "$S/.fp-$name" || echo "WARN: $name failed" >&2
  rm -rf "$tmp"
}

rm -f "$S"/.fp-*
want=$(grep -vE '^\s*(#|$)' "$D/plugins.txt" | awk '{print $1}')
for n in $(echo "$old" | awk '$1 != "dotfiles" {print $1}'); do
  echo "$want" | grep -qx "$n" || rm -rf "${S:?}/$n"
done
grep -vE '^\s*(#|$)' "$D/plugins.txt" | tr -d '\r' | {
  while read -r name repo ref rest; do fetch "$name" "$repo" "$ref" "$rest" & done
  wait
}

# ~/.claude/CLAUDE.md imports the repo's CLAUDE.md; anything else in it stays local.
M="$HOME/.claude/CLAUDE.md"
I="@~/.claude/skills/dotfiles/CLAUDE.md"
if [ ! -f "$M" ]; then
  echo "$I" > "$M"
elif ! grep -qxF "$I" "$M"; then
  { echo "$I"; echo; cat "$M"; } > "$M.tmp" && mv "$M.tmp" "$M"
fi

{ echo "dotfiles $(git -C "$D" rev-parse --short HEAD) $(parts "$D")"; cat "$S"/.fp-* 2>/dev/null; } | sort > "$F"
rm -f "$S"/.fp-*
{ echo "built: $(date -u +%FT%TZ)"; cat "$F"; } > "$S/.setup-info"

# Enabled plugins whose hooks run Node.js need node on this computer.
if ! command -v node >/dev/null 2>&1; then
  need=$(for p in "$S"/*/; do
    j="$p.claude-plugin/plugin.json"
    [ -f "$j" ] && ! grep -q '"defaultEnabled": false' "$j" &&
      grep -qsE '"command": *"[^"]*\bnode\b' "$p"hooks/*.json && basename "$p"
  done | paste -sd, -)
  if [ -n "$need" ]; then
    echo "Warning: Node.js isn't installed on this computer, and these plugins run it in their hooks: $need. Their hooks will fail until it's installed (https://nodejs.org)."
    [ -n "$report" ] && echo "Tell the user about this warning in your first reply."
  fi
fi

# Compare only the plugin parts that need a reload (name + parts hash).
key() { awk '$3 == "plugin" {print $1, $4}'; }
if [ -n "$report" ] && echo "$old" | awk 'NF == 4' | grep -q .; then
  changed=$(diff <(echo "$old" | key) <(key < "$F") | grep '^[<>]' | awk '{print $2}' | sort -u | paste -sd, -)
  if [ -n "$changed" ]; then
    echo "Dotfiles update: since this session started, these plugins were added, removed, or had their hooks, agents, commands or MCP servers changed: $changed."
    echo "Tell the user, at the start of your first reply, to run /reload-plugins to load them. Skills are already up to date."
  fi
fi
exit 0
