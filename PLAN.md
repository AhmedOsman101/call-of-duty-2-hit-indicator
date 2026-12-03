# CoD2 SP Tweaks — Implementation Plan (folder/repo still `hitindicator`)

## Goal
Singleplayer-only hit feedback for Call of Duty 2 v1.3, with no changes to the game install.

## Requirements (from request)
1. Verify that a bullet hit an enemy.
2. Distinguish a body hit from a headshot.
3. Confirm when the hit killed the enemy.
4. Prefer PUBG-style X marker; HUD damage text is an acceptable/additional fallback.
5. Show a per-mission kill count (added on user request).
6. Red X only for headshots; lethal hits get a second offset X (double marker).
7. Distinct body/head/kill sounds. (Stacked kill toasts were requested, then explicitly dropped.)
9. Remove singleplayer weapon recoil completely.
10. Allow accidental friendly fire without failing the mission.

## Design
- **Hook point:** override stock `maps/_load.gsc` (verbatim v1.3 copy + one line). Every SP map calls `maps\_load::main()`, so a single hook covers the whole campaign. Pattern taken from Letlev Edition v1.4 (`thread maps\_damagefeedback::init();`).
- **Detection:** per-AI `waittill("damage", damage, attacker, dir, point, cause)` threads (`getAIArray()` refresh loop). Pattern taken from the community `_damagefeedback.gsc` (MikeD / UGX). `self.damageLocation` gives `head`/`helmet` vs body; `self.health <= 0` plus Letlev's `damage >= self.health * -1` alive-before-hit guard gives the kill. A `hi_dead_confirmed` flag suppresses repeated notifies from corpses.
- **Feedback (user clarified: cursor position is fine):** crosshair X using the stock `damage_feedback` shader. White on body hit, red only on headshot. A lethal hit (body or head) additionally shows a second X offset by 4px, replacing Letlev's shrink animation with a real "double marker". No world-to-screen projection needed.
- **Sound:** optional, via custom aliases appended to a verbatim copy of `iw_sound2.csv`. Body uses Letlev's 0.13s `head_marker_v2a`, headshot uses the user's CS:GO wav trimmed from 1.97s to 0.7s (energy ends at ~0.7s), kill uses Letlev's 0.36s `flesh_06`.
- **Damage text:** `BODY HIT n` / `HEADSHOT n` / `KILL` below the crosshair, toggled by `hi_text`. CoD2 rejects letter-containing HUD strings unless they are precached localized strings; dynamic numbers are set separately with `"" + int` coercion (an int passed to `setText` is interpreted as a string-table index). Strings live in `localizedstrings/hitindicator.str` and are shipped both loose and inside `localized_english_iw15.iwd`. Script keys are `HITINDICATOR_<REFERENCE>` — CoD2 derives a key from the `.str` filename, confirmed against stock `beltot.str` → `BELTOT_*` and Back2Uo `back2uomod.str` → `BACK2UOMOD_*`. Awaiting in-game confirmation.
- **Kill counter:** `KILLS: n` HUD element in the top-right corner (top-left is used by objectives and the "Game Saved" message), incremented once per enemy killed by the player during the current mission. One label per count is created with its text once, then only alpha is toggled during play — rewriting text on a live HUD element blanks it in SP. Labels 0..200 are pre-created at map load; beyond that the pool grows lazily as a fallback (mid-mission element creation does not render text reliably). `self.hi_counted` guards the counter; `hi_dead_confirmed` guards all post-kill feedback.
- **No recoil:** reference implementation = ModDB "No Recoil v1" (`zzz_no_recoil.iwd`), which zeroes `hip/ads Gun/View Kick*` fields in `weapons/mp/*`. Applied the same edit to the 29 stock `weapons/sp/*` files that contain kick fields (862 values), leaving every other field byte-identical. Always active; no runtime toggle is possible because weapon files load at map start.
- **Friendly fire:** override `maps/_spawner.gsc` (verbatim stock + 5 lines). `killfriends_missionfail()` returns immediately when `getcvarint("friendly_fire") == 1` — the same guard Letlev Edition uses. `friendly_fire` defaults to 1, set to 0 to restore stock mission-fail behaviour.
- **Toggles:** `hi_enabled`, `hi_text`, `hi_sound`, `hi_count`, `friendly_fire`.

## Constraints
- Write ONLY inside `/e/Mods/CoD2/hitindicator/`. Game directory is read-only (user is playing).
- No `.iwd` packing that could shadow the user's current mod when not selected.

## Verification (without launching the game)
1. Every referenced GSC function/property exists in stock v1.3 scripts or in the proven reference.
2. `_load.gsc` differs from stock by exactly one inserted line.
3. GSC braces/parens balanced; no undefined labels.
4. All asset paths referenced exist in the mod or stock IWDs.
5. CSV column count matches stock rows; wavs are valid RIFF files.
6. README documents install paths and toggles.

## Acceptance
Loading the mod via `fs_game` in a stock SP map shows a white X on body shots, a red X on headshots, a double X of the matching color on lethal hits, and a `KILLS: n` counter. No files in the game install are modified.

## Verification performed (static; game was running, so not launched)
1. `_load.gsc` diff vs stock v1.3: exactly one added 3-line block (comment + hook + blank), nothing else.
2. GSC balance (final version): `_hitindicator.gsc` 363 lines, 22/22 braces, 172/172 parens. `_spawner.gsc` is verbatim stock + one 5-line guard, 545/545 braces and 2862/2862 parens. Kill-toast code fully removed. No UI menu override remains. 29 SP weapon files override stock, with only kick fields changed (verified by tokenized diff: 0 unexpected changes). `_load.gsc` 348/349 is the stock file's own pre-existing imbalance (comment/`#/` block), unchanged by this mod.
2b. Post-playtest fixes: marker size reduced (24 base / 30 kill, cap 38); `hi_dead_confirmed` set on any lethal notify so scripted-death corpses stop emitting markers; kill counter moved to a global HUD element with 10 Hz refresh, explicit color/alpha and high sort so it stays visible.
3. Every GSC function used (`precacheShader`, `getcvar`, `setcvar`, `newHudElem`, `getAIArray`, `isdefined`, `waittill`, `setShader`, `scaleOverTime`, `fadeOverTime`, `setText`, `playlocalsound`) verified present in the stock/Letlev corpus. `true`/`false`, `return;`, `+=`, `++`, `continue`, `else if` all verified in stock scripts.
4. Per-AI watcher pattern cross-checked against Letlev v1.4 `_spawner.gsc` (`self thread maps\_damagefeedback::monitorDamage()` for axis AI).
5. Sound CSV diff: stock `iw_sound2.csv` + 3 appended rows only; new rows have matching field count. Five wavs referenced by aliases all have valid RIFF/WAVE headers. CS:GO wav trimmed to 0.70s and resampled from 48kHz to 44.1kHz/2ch/16-bit to match game assets; Letlev sounds are 44.1kHz.
6. Game directory untouched — all source files were read from IWDs, all writes went to `E:\Mods\CoD2\hitindicator\`.

Runtime verification (in-game) is the remaining step for the user; see README install instructions.
