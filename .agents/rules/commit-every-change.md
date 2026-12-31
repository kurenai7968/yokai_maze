# Commit Every Change

- 每次完成程式碼/資產/文件改動後，必須立即 `git commit`（驗證通過後），不要累積未提交的變更。
- Commit message 使用 Conventional Commits（`feat:` / `fix:` / `chore:` / `docs:` / `test:`），簡述改了什麼。
- 一個邏輯改動一個 commit；不相關的改動分開提交。
- 只 commit，不自動 `git push`；除非使用者明確要求才 push（避免觸發 GitHub Actions 額度）。
