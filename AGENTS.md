# Agent notes

This directory is the source of truth for the **CoD2 Hit Indicators** singleplayer mod.

- Git remote: `https://github.com/AhmedOsman101/call-of-duty-2-hit-indicator.git` (`origin/main`).
- The user has authorized **committing and pushing changes here** — no need to ask each time.
- Keep `E:\Call of Duty 2` read-only. Changes are made here, then copied into
  `<Call of Duty 2>\mods\hitindicator` for testing. Never edit saves, configs,
  or the running game process.
- Before committing: verify GSC brace/paren balance, that `maps/_load.gsc`
  differs from stock only by the hook, and that every sound alias target exists.
- The desktop shortcut already carries `+set fs_game mods/hitindicator`.
