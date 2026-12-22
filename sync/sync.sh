#!/usr/bin/env bash
# Pull the box skill and MCP config from the marketplace plugin in simular-ai/box-plugin
# (claude-code/) and apply this repo's directory-only edits (sync/directory.patch).
#
# Run by hand before a resubmission to the Claude plugin directory; it never commits.
# Every commit to this repo's main is rescanned by the directory, so changes land through a PR.
#
#   sync/sync.sh [REF]          write the synced files into the working tree (REF: box-plugin ref, default main)
#   sync/sync.sh --check [REF]  write nothing; exit 3 if the synced files differ from what is checked in
#   sync/sync.sh --make-patch [REF]
#                               rewrite sync/directory.patch as the difference between upstream's
#                               SKILL.md and the checked-in one (after you edit the checked-in one by hand)
#
# The CLI pin (@simular-ai/box@X.Y.Z) is taken from upstream. The patch is written against a
# placeholder pin, so a CLI bump upstream doesn't break it. If upstream text around an edit
# changed, `git apply` fails: refresh sync/directory.patch by hand (see sync/README.md).
set -euo pipefail

mode=sync
case "${1:-}" in
  --check) mode=check; shift ;;
  --make-patch) mode=make-patch; shift ;;
esac
ref="${1:-main}"
# BOX_PLUGIN_RAW overrides the source for tests (a file:// URL works).
upstream="${BOX_PLUGIN_RAW:-https://raw.githubusercontent.com/simular-ai/box-plugin/${ref}/claude-code}"
root="$(cd "$(dirname "$0")/.." && pwd)"
files=(skills/box/SKILL.md .mcp.json)
pin_re='@simular-ai/box@[0-9]+\.[0-9]+\.[0-9]+'

work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT

for f in "${files[@]}"; do
  mkdir -p "$work/$(dirname "$f")"
  curl -fsSL --max-time 30 --retry 2 -o "$work/$f" "$upstream/$f"
done

skill="$work/skills/box/SKILL.md"
pins=$(grep -oE "$pin_re" "$skill" | sort -u)
if [ "$(printf '%s\n' "$pins" | grep -c .)" -ne 1 ]; then
  echo "upstream SKILL.md must pin one CLI version, found:" >&2; echo "$pins" >&2; exit 1
fi
sed -i -E "s#${pin_re}#@simular-ai/box@PIN#g" "$skill"

if [ "$mode" = make-patch ]; then
  mkdir -p "$work/b/skills/box"
  sed -E "s#${pin_re}#@simular-ai/box@PIN#g" "$root/skills/box/SKILL.md" > "$work/b/skills/box/SKILL.md"
  mkdir -p "$work/a/skills/box" && cp "$skill" "$work/a/skills/box/SKILL.md"
  (cd "$work" && git diff --no-index -U1 --no-prefix a/skills/box/SKILL.md b/skills/box/SKILL.md || true) \
    | grep -v '^index ' \
    | sed -E 's#^diff --git a/(.*) b/.*#diff --git a/\1 b/\1#; s#^--- a/#--- a/#; s#^\+\+\+ b/#+++ b/#' \
    > "$root/sync/directory.patch"
  echo "wrote sync/directory.patch against box-plugin@${ref}"
  exit 0
fi

git -C "$work" init -q
if ! git -C "$work" apply --whitespace=nowarn "$root/sync/directory.patch"; then
  echo "sync/directory.patch no longer applies to box-plugin@${ref}: refresh it (sync/README.md)" >&2
  exit 1
fi
sed -i "s#@simular-ai/box@PIN#${pins}#g" "$skill"

changed=()
for f in "${files[@]}"; do
  cmp -s "$work/$f" "$root/$f" || changed+=("$f")
done

if [ "${#changed[@]}" -eq 0 ]; then
  echo "In sync with box-plugin@${ref} (CLI ${pins#@simular-ai/box@})."
  exit 0
fi

if [ "$mode" = check ]; then
  echo "Differs from box-plugin@${ref} (upstream CLI ${pins#@simular-ai/box@}):"
  for f in "${changed[@]}"; do diff -u "$root/$f" "$work/$f" || true; done
  exit 3
fi

for f in "${changed[@]}"; do cp "$work/$f" "$root/$f"; echo "updated $f"; done
cat <<EOF

Upstream CLI pin: ${pins}. Before you open the PR:
- move every other @simular-ai/box@X.Y.Z pin in this repo (README.md) to the same version; CI checks they match;
- bump "version" in .claude-plugin/plugin.json;
- review the diff (git diff): the directory reviews exactly what lands on main.
EOF
