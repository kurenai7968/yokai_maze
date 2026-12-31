# Commit Every Change

- After completing any change to code, assets, or docs, and once verification passes, immediately run `git commit`. Do not let uncommitted changes accumulate.
- Use Conventional Commits for messages (`feat:` / `fix:` / `chore:` / `docs:` / `test:`) with a brief description of what changed.
- One logical change per commit; commit unrelated changes separately.
- Commit only; never `git push` automatically unless the user explicitly asks (to avoid consuming GitHub Actions quota).
