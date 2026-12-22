#!/bin/sh
# 用 .githooks/commit-msg 檢查已經存在的 commit。給 CI 用：本機的 hook 可以被 --no-verify 跳過
#   執行：sh scripts/check-commits.sh origin/master..HEAD
# 參數和 git rev-list 相同。全部合格回報 0，有任何一個不合格回報 1。
cd "$(dirname "$0")/.." || exit 1
[ $# -gt 0 ] || { echo '請給 commit 範圍，例如 origin/master..HEAD' >&2; exit 1; }

commits=$(git rev-list --reverse "$@") || exit 1
message=$(mktemp) || exit 1
trap 'rm -f "$message"' EXIT

failed=0
count=0
for commit in $commits; do
  count=$((count + 1))
  git log -1 --format=%B "$commit" > "$message" || exit 1
  if ! reason=$(sh .githooks/commit-msg "$message"); then
    git log -1 --format='失敗  %h %s' "$commit"
    echo "        $reason"
    failed=1
  fi
done

echo "檢查了 $count 個 commit"
exit "$failed"
