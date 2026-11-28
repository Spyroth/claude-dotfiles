#!/bin/bash
# Installs every plugin in plugins.txt into ~/.claude/skills/<name>.
# --pull: update this repo first, and print a notice for Claude if anything
#         changed (used by the session-start hook).
D="$(cd "$(dirname "$0")" && pwd)"
S="$HOME/.claude/skills"
F="$S/.fingerprint"
mkdir -p "$S"
old=$(cat "$F" 2>/dev/null)
[ "$1" = "--pull" ] && git -C "$D" pull -q --ff-only

fetch() {
  local name=$1 repo=$2 ref=$3 sub=$4 tmp sha
  tmp=$(mktemp -d)
  if [ -z "$sub" ]; then
    git clone -q --depth 1 -b "$ref" "https://github.com/$repo" "$tmp/p" &&
    sha=$(git -C "$tmp/p" rev-parse --short HEAD)
  else
    git clone -q --depth 1 -b "$ref" --filter=blob:none --sparse "https://github.com/$repo" "$tmp/r" &&
    git -C "$tmp/r" sparse-checkout set "$sub" &&
    sha=$(git -C "$tmp/r" rev-parse --short HEAD) &&
    mv "$tmp/r/$sub" "$tmp/p"
  fi && rm -rf "$S/$name" && mv "$tmp/p" "$S/$name" &&
    echo "$name $sha" > "$S/.fp-$name" || echo "WARN: $name failed" >&2
  rm -rf "$tmp"
}

rm -f "$S"/.fp-*
want=$(grep -vE '^\s*(#|$)' "$D/plugins.txt" | awk '{print $1}')
for n in $(echo "$old" | awk '$1 != "dotfiles" {print $1}'); do
  echo "$want" | grep -qx "$n" || rm -rf "${S:?}/$n"
done
grep -vE '^\s*(#|$)' "$D/plugins.txt" | {
  while read -r name repo ref sub; do fetch "$name" "$repo" "$ref" "$sub" & done
  wait
}

[ -f "$D/CLAUDE.md" ] && cp "$D/CLAUDE.md" "$HOME/.claude/CLAUDE.md"
{ echo "dotfiles $(git -C "$D" rev-parse --short HEAD)"; cat "$S"/.fp-* 2>/dev/null; } | sort > "$F"
rm -f "$S"/.fp-*
{ echo "built: $(date -u +%FT%TZ)"; cat "$F"; } > "$S/.setup-info"

if [ "$1" = "--pull" ] && [ "$old" != "$(cat "$F")" ]; then
  echo "Dotfiles update: the plugin setup changed since this session's image was built."
  diff <(echo "$old") "$F" | grep '^[<>]' | sed 's/^</  before:/; s/^>/  now:   /'
  echo "Tell the user, at the start of your first reply, to run /reload-plugins to load the changes."
fi
exit 0
