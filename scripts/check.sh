#!/bin/sh
# 檢查這個 pack 自己有沒有寫壞。只檢查，不修改 repo 裡的檔案。
#   執行：sh scripts/check.sh
# 全部通過回報 0，有任何一項失敗回報 1。會跑完所有項目，一次列出全部問題。
export LC_ALL=C
cd "$(dirname "$0")/.." || exit 1

failed=0
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT

pass() { echo "通過  $1"; }
fail() { echo "失敗  $1"; failed=1; }
# 這台電腦缺少工具時略過；在 CI 上不能略過，否則會變成沒檢查卻亮綠燈
skip() {
  if [ -n "$CI" ]; then fail "$1（CI 上不能略過）"; else echo "略過  $1"; fi
}
# 有問題就列出來並算失敗，沒有問題就算通過。$1 = 項目名稱，$2 = 找到的問題
report() {
  if [ -z "$2" ]; then pass "$1"; else fail "$1"; printf '%s\n' "$2" | sed 's/^/        /'; fi
}

# 檢查 1：settings.json 是合法的 JSON。sh 不會解析 JSON，借用電腦上現成的工具
name='settings.json 是合法的 JSON'
json=adapters/claude-code/settings.json
if command -v jq >/dev/null 2>&1; then
  report "$name" "$(jq empty "$json" 2>&1)"
elif command -v powershell.exe >/dev/null 2>&1; then
  if powershell.exe -NoProfile -Command "\$ErrorActionPreference = 'Stop'; [void](Get-Content -Raw -Encoding UTF8 '$json' | ConvertFrom-Json)" >/dev/null 2>&1; then
    pass "$name"
  else
    fail "$name"
  fi
else
  skip "$name：找不到 jq 或 PowerShell"
fi

# 檢查 2：install.ps1 只能有英文字元（PowerShell 5.1 會讀錯沒有 BOM 的 UTF-8）
report 'install.ps1 只有 ASCII 字元' "$(tr -d '\r\t' < install.ps1 | grep -n '[^ -~]')"

# 檢查 3：每個 skill 的 name 等於資料夾名稱，而且有 description
problems=$(
  for dir in skills/*/; do
    folder=$(basename "$dir")
    if [ ! -f "$dir/SKILL.md" ]; then echo "$folder：沒有 SKILL.md"; continue; fi
    # 只取開頭兩個 --- 中間的內容；中間有空行代表少了結尾的 ---，什麼都不輸出
    head=$(tr -d '\r' < "$dir/SKILL.md" | awk '
      NR == 1 { if ($0 != "---") exit; next }
      $0 == "" { exit }
      $0 == "---" { printf "%s", text; exit }
      { text = text $0 "\n" }')
    printf '%s\n' "$head" | grep -Fqx "name: $folder" || echo "$folder：name 和資料夾名稱不同"
    printf '%s\n' "$head" | grep -q '^description: *[^ ]' || echo "$folder：沒有 description"
  done
)
report 'skill 的 name 和 description' "$problems"

# 檢查 4：範本的版本號等於 README 版本紀錄的最後一筆
template=$(sed -n 's/.*<!-- pack-template: \(v[0-9.]*\).*/\1/p' templates/AGENTS.md | head -n 1)
readme=$(sed -n 's/^| \(v[0-9][0-9.]*\) |.*/\1/p' README.md | tail -n 1)
if [ -n "$template" ] && [ "$template" = "$readme" ]; then
  pass "版本號一致（$template）"
else
  fail "版本號不一致：templates/AGENTS.md 是 ${template:-找不到}，README.md 是 ${readme:-找不到}"
fi

# 檢查 5：`testing` skill, Section 12 這類引用，指到的章節真的存在
# 只認得「skill 名稱後面直接接章節編號」的寫法。README 的版本紀錄是歷史，不檢查
problems=$(
  for file in AGENTS.md README.md skills/*/SKILL.md templates/*.md adapters/*/README.md; do
    sed 's/^| v[0-9].*//' "$file" |
      grep -noE '`[a-z-]+`( skill)?,? (\(?Section )?[0-9]+([-.][A-Z0-9]+)*' |
      while IFS=: read -r line ref; do
        skill=$(printf '%s' "$ref" | cut -d '`' -f 2)
        [ -f "skills/$skill/SKILL.md" ] || continue
        number=$(printf '%s' "${ref##* }" | sed 's/\./\\./g')
        grep -Eq "^##+ +$number([. ]|\$)" "skills/$skill/SKILL.md" || echo "$file:$line 找不到 $ref"
      done
  done
)
report '章節引用' "$problems"

# 檢查 6：install.sh 和 install.ps1 裝出來的檔案完全相同（只能在 Windows 的 Git Bash 比對）
name='兩支安裝腳本的結果相同'
if command -v powershell.exe >/dev/null 2>&1 && command -v cygpath >/dev/null 2>&1; then
  mkdir "$tmp/sh" "$tmp/ps"
  if ! bash install.sh "$tmp/sh" >"$tmp/log" 2>&1; then
    report "$name" "install.sh 執行失敗：$(tail -n 5 "$tmp/log")"
  elif ! powershell.exe -NoProfile -ExecutionPolicy Bypass -File install.ps1 -Target "$(cygpath -w "$tmp/ps")" >"$tmp/log" 2>&1; then
    report "$name" "install.ps1 執行失敗：$(tail -n 5 "$tmp/log")"
  else
    report "$name" "$(cd "$tmp" && diff -rq sh ps 2>&1)"
  fi
else
  skip "$name：需要 Windows 的 Git Bash"
fi

echo
if [ "$failed" = 0 ]; then echo '沒有發現問題'; else echo '有檢查沒通過，請看上面標示「失敗」的項目'; fi
exit "$failed"
