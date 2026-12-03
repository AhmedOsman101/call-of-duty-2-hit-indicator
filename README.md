# CoD2 SP Tweaks (formerly Hit Indicators)

A small, standalone mod for **Call of Duty 2 v1.3 (singleplayer)**. It adds hit
feedback, a kill counter, zero weapon recoil, and allows accidental friendly
fire without failing the mission. The folder, repo, and `fs_game` name remain
`hitindicator` for compatibility with existing saves and shortcuts.

When one of your bullets hits an enemy:

| Event | Crosshair | HUD text | Sound |
|---|---|---|---|
| Body hit | White X (grows slightly with each hit) | `BODY HIT <damage>` | Letlev's short hit tick |
| Headshot | Red X | `HEADSHOT <damage>` | trimmed CS:GO headshot |
| Fatal body hit | Double white X | `KILL` | distinct kill thud |
| Fatal headshot | Double red X | `HEADSHOT KILL` | distinct kill thud |

Red is now reserved for headshots — a body-shot kill stays white and is marked
by the second, slightly offset X instead. The X is drawn at the crosshair (not
at a 3D world position), so it works with any weapon, at any range, without
world-to-screen projection.

A `KILLS: n` counter is shown in the top-right corner. It counts enemies killed
by **your** bullets during the current mission, resets at each mission load,
and cannot double-count the same enemy.

**No recoil:** 29 `weapons/sp/*` files are overridden with every
`hipGunKick*`, `adsGunKick*`, `hipViewKick*` and `adsViewKick*` value set to 0.
That removes both the weapon-model jump and the camera kick for all
singleplayer weapons. It is always active from map load; weapon definitions
are read when the map starts, so a runtime on/off toggle is not possible.

**Friendly fire:** accidentally shooting an ally no longer fails the mission.
`maps/_spawner.gsc` is overridden with one guard at the start of
`killfriends_missionfail()`, reading the same `friendly_fire` cvar Letlev
Edition uses. It defaults to `1` (allowed); set `friendly_fire 0` in the
console to restore the stock mission-fail behaviour.

This is **not** an executable and does not patch `CoD2SP_s.exe`. It only adds
GSC scripts, sound files, and one script hook. Nothing in the game install
is modified.

---

## Install

1. Copy this whole `hitindicator` folder into your game directory so you end up with:

   ```
   <Call of Duty 2>\mods\hitindicator\maps\_load.gsc
   <Call of Duty 2>\mods\hitindicator\maps\_hitindicator.gsc
   <Call of Duty 2>\mods\hitindicator\soundaliases\iw_sound2.csv
   <Call of Duty 2>\mods\hitindicator\sound\misc\hi_hit.wav
   <Call of Duty 2>\mods\hitindicator\sound\misc\hi_head.wav
   ```

2. Start the game with the mod selected:

   ```
   CoD2SP_s.exe +set fs_game mods/hitindicator
   ```

   Replace `CoD2SP_s.exe` with the full path if you launch from a shortcut.

3. Start any campaign mission. Shoot an enemy — the X appears at the crosshair.

**Note:** `fs_game` must point at a folder *inside* the game directory. This mod
lives at `E:\Mods\CoD2\hitindicator` for storage; copy it into the game's `mods`
folder before launching. Do not run it directly from the storage location.

### Uninstall

Launch without `fs_game` (or with your previous mod), then delete
`<Call of Duty 2>\mods\hitindicator`. No saved games or configs are changed.

---

## Console variables

Set these in the console (`~`) or in `config.cfg`. Changes to `hi_text` and
`hi_sound` take effect immediately; `hi_enabled` and `hi_count` require a map
restart (the HUD elements are created at map load).

| Cvar | Default | Meaning |
|---|---|---|
| `hi_enabled` | `1` | Master switch. `0` disables the whole mod. |
| `hi_text` | `1` | Show damage text under the crosshair. |
| `hi_sound` | `1` | Play hit / headshot / kill sounds. |
| `hi_count` | `1` | Show the per-mission `KILLS: n` counter. |
| `friendly_fire` | `1` | Allow accidental friendly hits without failing the mission. `0` restores stock behaviour. |

Example: `set hi_text 0` if you only want the X marker.

---

## Compatibility

- **Letlev Edition / other SP mods:** both use a modified `maps/_load.gsc`.
  Only one `_load.gsc` can be active. Launching with `fs_game mods/hitindicator`
  makes this mod's file win; do not also load another mod that replaces
  `_load.gsc` at the same time. The two hitmarker implementations are otherwise
  independent — you do not need Letlev for this mod.
- **Localized strings:** `localized_english_iw15.iwd` (plus a loose copy at
  `localizedstrings/hitindicator.str`) supplies the `BODY HIT`, `HEADSHOT`,
  `KILL`, `HEADSHOT KILL` and `KILLS` labels. Keep both files together when
  copying the mod; without them the text falls back to raw keys or errors.
- **Multiplayer:** the hook is in the SP load script, so MP is untouched.
- **Game version:** built against the stock v1.3 files in this installation
  (`maps/_load.gsc`, `soundaliases/iw_sound2.csv`). Using a different version
  may require re-copying those two files from that version.

---

## Troubleshooting

- **"Save game saved with different script files":** normal when loading a save
  made before this mod (or with different scripts). This mod replaces
  `maps/_load.gsc`, so the save's script state no longer matches. You can
  normally keep playing; for a clean script state, start a new campaign or
  restart the mission from the beginning. If the marker or kill counter looks
  wrong after loading an old save, restart that mission. Saves made while the
  mod is active load without this warning.
- **No marker at all:** confirm you launched with `+set fs_game mods/hitindicator`
  and that `hi_enabled` is `1`. Check the console for GSC script errors.
- **Marker shows but no text:** `hi_text` is `0`, or the localized strings did
  not load — check `console.log` for `localized string ... not precached`.
- **Marker shows but no sound:** `hi_sound` is `0`, or the game did not load the
  custom sound aliases. Visual feedback still works; sound is optional.
- **Headshots show white X:** the engine reports `damageLocation` as `helmet`
  or `head`; both are handled. Some custom weapons may report no location and
  are treated as body hits.
- **No kill confirmation / counter not updating:** the fatal-damage notify
  must come from your own bullet. Environment deaths and kills by friendly AI
  do not count (by design). The counter resets when a new mission loads.

---

## Files

```
hitindicator/
  PLAN.md                     design + verification plan
  README.md                   this file
  maps/_load.gsc              stock v1.3 file + one hook line
   weapons/sp/* (29 files) no-recoil weapon definitions
   maps/_spawner.gsc           stock file + friendly_fire guard
  maps/_hitindicator.gsc      all hit detection and HUD feedback
  soundaliases/iw_sound2.csv  stock file + 3 appended hit aliases
  sound/misc/hi_body.wav      Letlev 0.13 s body-hit tick
  sound/misc/csgo_head_trim.wav  your CS:GO headshot, trimmed to 0.7 s
  sound/misc/hi_kill.wav      Letlev 0.36 s kill thud
  sound/misc/hi_hit.wav       original 0.03 s click (unused)
  sound/misc/hi_head.wav      original stock headshot (unused)
  sound/misc/cs-go-headshot-sound.*  original drop (unused)
```

## References studied

- Stock CoD2 `maps/mp/gametypes/_damagefeedback.gsc` and `damage_feedback` shader
  (read from `iw_07.iwd` / `iw_08.iwd` / `iw_13.iwd`).
- Letlev Edition v1.4 `maps/_damagefeedback.gsc` and its `_load.gsc` hook
  (the proven CoD2 SP hitmarker approach).
- Community `maps/_damagefeedback.gsc` / `HitTest()` pattern (MikeD, UGX-Mods),
  which uses per-AI `waittill("damage")`.
- Stock `animscripts/pain.gsc` and `animscripts/death.gsc` for the exact
  `damageLocation` values (`head`, `helmet`, ...).
