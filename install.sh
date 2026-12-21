#!/usr/bin/env bash
# Install the shared AI skill pack into a project.
#
#   Core (every tool): skills/* -> <target>/.agents/skills (same-name skills are replaced;
#                      re-run to upgrade); templates/AGENTS.md -> AGENTS.md and
#                      templates/glossary.md -> docs/glossary.md (only when missing)
#   Adapters:          adapters/<tool>/install.txt adds what one AI tool needs. Every
#                      adapter is applied unless --tools names a subset.
#   Skill folders belong to the pack: same-name skills are replaced, and project skills
#   that are not in the pack are listed, never deleted. The project's own files (AGENTS.md,
#   glossary, adapter rules files) are never edited. Install reports when they are behind:
#   a pack-template version mismatch in AGENTS.md, template rules missing from an
#   adapter's rules file, and a missing required line.
#
# Usage: bash path/to/skill-pack/install.sh [target-dir] [--tools claude-code,antigravity]
set -euo pipefail

pack="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

usage="Usage: bash install.sh [target-dir] [--tools claude-code,antigravity]"
target_arg=""
tools=""
while [ $# -gt 0 ]; do
  case "$1" in
    --tools)   tools="${2:?--tools needs a comma-separated list}"; shift 2 ;;
    --tools=*) tools="${1#--tools=}"; shift ;;
    -*)        echo "Unknown option '$1'. $usage" >&2; exit 1 ;;
    *)
      if [ -n "$target_arg" ]; then
        echo "Only one target directory is allowed (got '$target_arg' and '$1'). $usage" >&2
        exit 1
      fi
      target_arg="$1"; shift ;;
  esac
done
target_arg="${target_arg:-.}"
target="$(cd "$target_arg" && pwd)"

if [ "$target" = "$pack" ]; then
  echo "Target is the skill pack itself. Run from the project root or pass the project root." >&2
  exit 1
fi

# Adapters to apply
available=""
for d in "$pack"/adapters/*/; do
  [ -d "$d" ] && available="$available $(basename "$d")"
done
[ -n "$tools" ] || tools="$(echo $available | tr ' ' ',')"
selected=""
IFS=',' read -r -a requested <<< "$tools"
for t in "${requested[@]}"; do
  t="$(echo "$t" | tr -d '[:space:]')"
  [ -n "$t" ] || continue
  case " $available " in
    *" $t "*) selected="$selected $t" ;;
    *) echo "Unknown tool '$t'. Available adapters:$available" >&2; exit 1 ;;
  esac
done

install_skills() {  # $1 = destination dir relative to target
  local root="$target/$1" count=0 skill name
  mkdir -p "$root"
  for skill in "$pack"/skills/*/; do
    name="$(basename "$skill")"
    rm -rf "${root:?}/$name"
    cp -R "$skill" "$root/$name"
    count=$((count + 1))
  done
  echo "skills  -> $1 ($count skills)"
  # Skills the pack no longer has (removed or renamed) stay behind: list them, never delete
  for skill in "$root"/*/; do
    [ -d "$skill" ] || continue
    name="$(basename "$skill")"
    [ -d "$pack/skills/$name" ] || echo "WARNING: $1/$name is not in the pack (removed, renamed, or the project's own skill). Delete it by hand if it came from the pack." >&2
  done
}

existed=0
copy_if_missing() {  # $1 = source file, $2 = destination relative to target; sets existed
  local to="$target/$2"
  if [ -e "$to" ]; then
    echo "skip    $2 (already exists)"
    existed=1
    return
  fi
  mkdir -p "$(dirname "$to")"
  cp "$1" "$to"
  echo "added   $2"
  existed=0
}

# Rules files keep one quoted rule per line, e.g.   "Bash(git push*--force*)",
# A template "deny" rule must be in the project's deny list too: a rule the pack tightened
# (e.g. ask -> deny) is reported until the project moves it. Any other rule counts as present
# in any list, so a project may make it stricter on purpose.
show_missing_rules() {  # $1 = template, $2 = project file, $3 = label
  local missing="" list="" line rule hay all deny
  all="$(cat "$2")"
  # The deny array only, whether the file is pretty-printed or on one line
  deny="$(tr '\r\n' '  ' < "$2" | grep -o '"deny"[[:space:]]*:[[:space:]]*\[[^]]*\]' || true)"
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%$'\r'}"
    case "$line" in
      *'": ['*)
        list="${line#*\"}"
        list="${list%%\"*}"
        ;;
      *'"'*'('*')"'*)
        rule="${line#*\"}"
        rule="${rule%\"*}"
        if [ "$list" = deny ]; then hay="$deny"; else hay="$all"; fi
        grep -qF -- "\"$rule\"" <<< "$hay" || missing="$missing  $list"$'\t'"$rule"$'\n'
        ;;
    esac
  done < "$1"
  if [ -n "$missing" ]; then
    echo "WARNING: $3 lacks rules from the current template. Add the ones you want:" >&2
    printf '%s' "$missing" >&2
  fi
}

template_version() {
  { grep -o 'pack-template: *v[0-9.]*' "$1" || true; } | head -n 1 | sed 's/.*: *//'
}

trim() { sed 's/^[[:space:]]*//; s/[[:space:]]*$//'; }

# Core: every tool
install_skills .agents/skills
copy_if_missing "$pack/templates/AGENTS.md" AGENTS.md
agents_existed=$existed
copy_if_missing "$pack/templates/glossary.md" docs/glossary.md

# Adapters
notes=""
for tool in $selected; do
  dir="$pack/adapters/$tool"
  manifest="$dir/install.txt"
  [ -f "$manifest" ] || continue
  echo "adapter $tool"
  while IFS= read -r raw || [ -n "$raw" ]; do
    line="$(printf '%s' "${raw%$'\r'}" | trim)"
    case "$line" in ''|'#'*) continue ;; esac
    action="${line%%[[:space:]]*}"
    rest="$(printf '%s' "${line#"$action"}" | trim)"
    a1="${rest%%[[:space:]]*}"
    a2="$(printf '%s' "${rest#"$a1"}" | trim)"
    case "$action" in
      skills)
        install_skills "$a1"
        ;;
      file)
        copy_if_missing "$dir/$a1" "$a2"
        ;;
      rules)
        copy_if_missing "$dir/$a1" "$a2"
        if [ "$existed" = 1 ]; then show_missing_rules "$dir/$a1" "$target/$a2" "$a2"; fi
        ;;
      require-line)
        # Line must start with $a2; a UTF-8 BOM or CRLF line ending does not count against it
        if [ -f "$target/$a1" ] && LC_ALL=C awk -v p="$a2" \
             'NR == 1 { sub(/^\357\273\277/, "") } { sub(/\r$/, "") } index($0, p) == 1 { found = 1 } END { exit !found }' \
             "$target/$a1"; then
          :
        else
          echo "WARNING: $a1 has no line starting with '$a2'. The $tool adapter needs it." >&2
        fi
        ;;
      note)
        notes="$notes[$tool] $rest"$'\n'
        ;;
      *)
        echo "Unknown action '$action' in $manifest" >&2
        exit 1
        ;;
    esac
  done < "$manifest"
done

# Existing AGENTS.md: compare the template version marker
if [ "$agents_existed" = 1 ]; then
  pack_ver="$(template_version "$pack/templates/AGENTS.md")"
  proj_ver="$(template_version "$target/AGENTS.md")"
  if [ "$proj_ver" != "$pack_ver" ]; then
    echo "WARNING: AGENTS.md was made from template ${proj_ver:-unknown (no pack-template marker)}; the pack template is $pack_ver. Read README -> Version History, merge the new rules by hand, then update the pack-template marker." >&2
  fi
fi

echo
if [ -n "$notes" ]; then printf '%s' "$notes" | sed 's/^/Note: /'; fi
echo "Next: fill in the [placeholders] in AGENTS.md and docs/glossary.md."
