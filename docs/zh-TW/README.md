# 中文閱讀版

這個資料夾是 skill pack 的繁體中文對照版，**只供人閱讀**。英文版是唯一正本；兩者不一致時以英文版為準。Install 不會把這裡的檔案裝進專案。

## 閱讀順序

| 順序 | 中文版 | 內容 | 英文正本 | 翻譯自 commit |
|:---|:---|:---|:---|:---|
| 1 | [AGENTS.md 範本](agents-template.md) | 常駐規則：信任分區、Hard Rules、工作方式 | [templates/AGENTS.md](../../templates/AGENTS.md) | `4de3552` |
| 2 | [danger-zone](skills/danger-zone.md) | 套件、檔案、git、資料庫、對外連線的限制 | [SKILL.md](../../skills/danger-zone/SKILL.md) | `4de3552` |
| 3 | [testing](skills/testing.md) | 測試寫法、隔離、測試誠信 | [SKILL.md](../../skills/testing/SKILL.md) | `3ce6017` |
| 4 | [architecture](skills/architecture.md) | 目錄、分層、token 模式、前後端版本 | [SKILL.md](../../skills/architecture/SKILL.md) | `deb197d` |
| 用到再看 | [coding-standards](skills/coding-standards.md) | 分層、命名、錯誤處理、React | [SKILL.md](../../skills/coding-standards/SKILL.md) | `2ec5e81` |
| 用到再看 | [security-guidelines](skills/security-guidelines.md) | 輸入驗證、機密、CORS、SSRF | [SKILL.md](../../skills/security-guidelines/SKILL.md) | `0d08ee1` |
| 用到再看 | [logging](skills/logging.md) | Log 等級、遮罩、錯誤碼 | [SKILL.md](../../skills/logging/SKILL.md) | `0d08ee1` |
| 用到再看 | [git-commit](skills/git-commit.md) | Commit 格式與確認流程 | [SKILL.md](../../skills/git-commit/SKILL.md) | `2ec5e81` |
| 用到再看 | [create-pull-request](skills/create-pull-request.md) | Push 與開 PR 流程 | [SKILL.md](../../skills/create-pull-request/SKILL.md) | `0d08ee1` |
| 用到再看 | [ci-fix](skills/ci-fix.md) | CI 失敗的診斷與修正 | [SKILL.md](../../skills/ci-fix/SKILL.md) | `8ffb474` |
| 用到再看 | [web-performance-audit](skills/web-performance-audit.md) | 前端效能測量與修正 | [SKILL.md](../../skills/web-performance-audit/SKILL.md) | `0d08ee1` |

## 檢查是否過期

用該檔對應的 commit，在 repo 根目錄執行。沒有輸出就代表英文版在翻譯後沒有改過，例如：

```powershell
git diff 3ce6017 -- skills/testing/SKILL.md
```

## 翻譯原則

- 章節編號和英文版一致；指令、檔名和程式碼保留英文，程式碼註解翻成中文。
- 忠實翻譯，不摘要。標有「💡」的段落是補充說明，不是規則。
- 更新翻譯時，同時更新該檔開頭和上表的 commit。
