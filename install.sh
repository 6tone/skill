#!/usr/bin/env bash
# Install the shared AI skill pack into a project.
#
#   Core (every tool): skills/* -> <target>/.agents/skills (same-name skills are replaced;
#                      re-run to upgrade); templates/AGENTS.md -> AGENTS.md and
#                      templates/glossary.md -> docs/glossary.md (only when missing)
#   Adapters:          adapters/<tool>/install.txt adds what one AI tool needs. Every
#                      adapter is applied unless --tools names a subset.
#   Project skills:    docs/agent-skills/<name>/SKILL.md (committed with the project) is
#                      copied to every skills folder with a "generated copy" note; a name
#                      that clashes with a pack skill stops the install.
#   Installed skill folders are copies: same-name skills are replaced, and folders that are
#   in neither the pack nor docs/agent-skills are listed, never deleted. The project's own
#   files (AGENTS.md, glossary, docs/agent-skills, adapter rules files) are never edited. Install reports when they are behind:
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

# Prints "name=<value>" from a SKILL.md frontmatter ("name=" when the key is missing), or
# nothing when there is no closed frontmatter. BOM, CRLF and quotes do not matter.
frontmatter_name() {  # $1 = SKILL.md
  LC_ALL=C awk '
    NR == 1 { sub(/^\357\273\277/, "") }
    { sub(/\r$/, "") }
    NR == 1 { if ($0 !~ /^---[ \t]*$/) exit; next }
    /^---[ \t]*$/ { closed = 1; exit }
    !seen && /^name:/ {
      seen = 1; v = $0
      sub(/^name:[ \t]*/, "", v); sub(/[ \t]+$/, "", v)
      if (v ~ /^".*"$/ || v ~ /^\047.*\047$/) v = substr(v, 2, length(v) - 2)
    }
    END { if (closed) print "name=" v }' "$1"
}

# Project skills: docs/agent-skills/<name>/SKILL.md is the source (committed with the
# project); install copies them next to the pack skills and never edits the source.
project_skill_dir="docs/agent-skills"
project_skills=()
if [ -d "$target/$project_skill_dir" ]; then
  for item in "$target/$project_skill_dir"/* "$target/$project_skill_dir"/.[!.]*; do
    [ -e "$item" ] || continue
    name="$(basename "$item")"
    if [ ! -d "$item" ]; then
      echo "WARNING: $project_skill_dir/$name is not a skill folder; skipped." >&2
      continue
    fi
    if [ ! -f "$item/SKILL.md" ]; then
      echo "WARNING: $project_skill_dir/$name has no SKILL.md; skipped." >&2
      continue
    fi
    if [ -d "$pack/skills/$name" ]; then
      echo "$project_skill_dir/$name has the same name as a pack skill. Rename it (project skills start with 'project-')." >&2
      exit 1
    fi
    case "$name" in
      project-*) ;;
      *) echo "WARNING: $project_skill_dir/$name does not start with 'project-'. Rename it so it can never clash with a pack skill." >&2 ;;
    esac
    # Without frontmatter there is nothing to compare: add_copy_note warns about that
    fm="$(frontmatter_name "$item/SKILL.md")"
    if [ -n "$fm" ] && [ "$fm" != "name=$name" ]; then
      echo "WARNING: $project_skill_dir/$name/SKILL.md has frontmatter name '${fm#name=}'; it must equal the folder name '$name' or tools may not load the skill." >&2
    fi
    project_skills+=("$name")
  done
fi

# Marks an installed project skill as a copy, right after its frontmatter
# Plain bash read, not awk: some awk builds on Windows drop the \r of CRLF lines
add_copy_note() {  # $1 = installed SKILL.md, $2 = skill name
  local tmp="$1.tmp" line bare eol cr n=0 first=1 bad=0 done=0
  local note="<!-- Generated copy. Edit $project_skill_dir/$2/SKILL.md and re-run install. -->"
  while :; do
    if IFS= read -r line; then eol=$'\n'; elif [ -n "$line" ]; then eol=''; else break; fi
    bare="${line%$'\r'}"
    if [ "$first" = 1 ]; then
      bare="${bare#$'\xef\xbb\xbf'}"
      [[ "$bare" =~ ^---[[:blank:]]*$ ]] || bad=1
      first=0
    fi
    printf '%s%s' "$line" "$eol"
    if [ "$bad" = 0 ] && [ "$done" = 0 ] && [[ "$bare" =~ ^---[[:blank:]]*$ ]]; then
      n=$((n + 1))
      if [ "$n" = 2 ]; then
        cr=''; [ "$line" = "$bare" ] || cr=$'\r'
        [ -n "$eol" ] || printf '\n'  # closing --- at the end of the file: finish its line
        printf '%s%s\n' "$note" "$cr"
        done=1
      fi
    fi
  done < "$1" > "$tmp"
  if [ "$done" = 1 ]; then
    mv "$tmp" "$1"
  else
    rm -f "$tmp"
    # Warn once, not once per skills folder
    case " $no_frontmatter " in
      *" $2 "*) ;;
      *) echo "WARNING: $project_skill_dir/$2/SKILL.md has no frontmatter (name, description); copied without the copy note." >&2
         no_frontmatter="$no_frontmatter $2" ;;
    esac
  fi
}
no_frontmatter=""

is_project_skill() {  # $1 = name
  local p
  for p in ${project_skills[@]+"${project_skills[@]}"}; do [ "$p" = "$1" ] && return 0; done
  return 1
}

install_skills() {  # $1 = destination dir relative to target
  local root="$target/$1" count=0 skill name
  mkdir -p "$root"
  for skill in "$pack"/skills/*/; do
    name="$(basename "$skill")"
    rm -rf "${root:?}/$name"
    cp -R "$skill" "$root/$name"
    count=$((count + 1))
  done
  for name in ${project_skills[@]+"${project_skills[@]}"}; do
    rm -rf "${root:?}/$name"
    cp -R "$target/$project_skill_dir/$name" "$root/$name"
    add_copy_note "$root/$name/SKILL.md" "$name"
  done
  echo "skills  -> $1 ($count pack, ${#project_skills[@]} project)"
  # Skills that are gone from the pack and from docs/agent-skills stay behind: list them, never delete
  for skill in "$root"/*/; do
    [ -d "$skill" ] || continue
    name="$(basename "$skill")"
    [ -d "$pack/skills/$name" ] || is_project_skill "$name" || echo "WARNING: $1/$name is not in the pack or $project_skill_dir (removed, renamed, or added by hand). Delete it by hand, or move a project skill to $project_skill_dir." >&2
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
  # The deny array only, whether the file is pretty-printed or on one line. Strings are matched
  # whole: a "]" inside a rule, e.g. "Edit(src/[id].ts)", does not end the array
  deny="$(tr '\r\n' '  ' < "$2" | grep -oE '"deny"[[:space:]]*:[[:space:]]*\[([^]"]|"([^"\\]|\\.)*")*\]' || true)"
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
