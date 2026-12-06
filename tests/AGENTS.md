# BetterUI test conventions

## What these tests establish

Tests run real module code (sometimes extracted sections) in standalone Lua 5.1
with small purpose-built WoW doubles. They model selected behavior, **not** WoW's
taint engine, forbidden-table implementation, secret-value runtime, rendering, or
native event ordering. No external WoW simulator is involved.

For regressions, strengthen the relevant fixture to fail on the previous behavior
where feasible. Count real traversals/queries/setters instead of mirroring a
formula in an assertion. Mark explicit boundaries as forbidden or restricted in
the double, including entire exported subtrees. A zero-insecure-fields fixture
isn't proof of clean native callback arguments. Don't add redundant fixtures for
simple, reversible edits that existing coverage already exercises.

Known fixture omissions worth guarding when relevant: text before font setup;
different alphabet heights; native alpha rounding; setters resetting alpha;
acquisition before final spell identity/countdown creation; pooled anchors equal
to a previously applied offset; native getters lagging a dropdown selection.

## Commands (from repository root)

Most fixtures take no argument or an optional repository root. Some take a
**source filename** instead: do not pass `.` to those. For a full checkpoint:

```bash
for test in tests/*regression.lua; do
  case "$test" in
    tests/cinematics_regression.lua) lua "$test" Modules/QualityOfLife/Cinematics.lua ;;
    tests/damage_meter_names_regression.lua) lua "$test" Modules/Combat/DamageMeter.lua ;;
    tests/party_player_visibility_regression.lua|tests/unit_frame_secret_texture_regression.lua) lua "$test" Modules/UnitFrames/UnitFrames.lua ;;
    tests/talking_head_regression.lua) lua "$test" Modules/QualityOfLife/TalkingHead.lua ;;
    *) lua "$test" ;;
  esac || exit 1
done
lua tests/castbar_alignment.lua
lua tests/personal_resource_prerequisites.lua
lua tests/secondary_name_frames.lua
luac -p -o /dev/null Core/*.lua Modules/*/*.lua tests/*.lua
git diff --check
```

`-o /dev/null` prevents multi-file `luac` invocations from leaving a compiled
`luac.out` artifact. Syntax success says nothing about native API permission.

Use the smallest relevant test family during iteration; full-suite checks are
appropriate for a multi-module lifecycle/profile change or final commit checkpoint.

| Change boundary | Useful fixtures |
| --- | --- |
| Edit Mode session or UI | `addon_edit_mode`, `edit_mode_batch`, `edit_mode_reminders`, `standalone_settings` |
| Shared layout/storage | `edit_mode_profiles`, `config_sharing`, `per_character_settings`, `opt_in_defaults` |
| Secure reminders | `dungeon_preparation`, `encounter_poison_reminder`, `talent_reminders`, `legacy_icon_styling` |
| CDM pooling/cooldowns | `square_cooldown_icons`, `tricks_of_the_trade`, `cooldown_row_alignment`, relevant tracker fixture |
| Chat | `chat_style`, `chat_copy`, `chat_taint_diagnostics`, `whisper_alerts` |
| Hover/performance | `mouseover_frames`, `mouseover_frames_ui`, `native_updates`, `cdm_callback_capture` |

Table names are filename stems under `tests/` with `_regression.lua` appended.
`release_manifest_regression.lua` checks current runtime dependencies, media and
load order; update it when those contracts intentionally change.

Build and validate a local distribution outside the checkout with:

```bash
python3 tools/package_addon.py --output /tmp/opencode/BetterUI.zip
```

The tool follows `.pkgmeta`, validates every TOC entry and ZIP member, and retains
license/media attribution. For a structural-only move, add `--baseline REV` to
verify original runtime bytes, file modes, asset paths and exact TOC order/headers.
The pre-reorganization revision is `2ab035b`; historical source reads use its
original flat filenames. The tool does not publish, tag or change versions.

## Live evidence

Current source paths follow `BetterUI.toc`. For historical `git show REV:path`
comparisons, keep the paths that actually existed in REV (including former flat
root filenames); only present-day reads/loadfile calls use the new directories.

Update the existing validation documents linked from root `AGENTS.md`, rather
than making a new checklist for each patch. Separate source verification, modeled
test success, user confirmation, and pending cases. Don't make users manufacture
rare spec-switch timing or report other players merely to satisfy a checklist.
Use existing automatic coverage for such paths and record the live gap honestly.
