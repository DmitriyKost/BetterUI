# BetterUI Edit Mode pilot: live validation

The editor covers enabled Performance Monitor, General Utility, Spell History,
Custom Utility groups, Skyriding HUD, Pull Countdown and the Talent/Preparation/
Rogue Poison/Encounter Poison reminder family, Totem Frame and the enabled
visual Whisper Badge. The optional Upcoming Boss Abilities view now uses the
same editor (new live checks below, not covered by prior confirmations).
Other modules retain their
existing editing behavior.

Author feedback: the pilot works, settings-popup dragging works, and the editor
does not appear during combat. Individual persistence/interruption cases below
remain separate checks. The newer combat messages and extra behavior controls
still need live confirmation.

## Latest reported results

### Upcoming Boss Abilities (new; pending live confirmation)

- [ ] Enable Boss Abilities styling and Separate upcoming abilities; native
      Boss Abilities must be in Bars view; enable Long countdowns for the
      remaining long-range queue.
- [ ] Edit Mode shows a static 1–6-row preview (default 3). Drag, size, Apply/Discard, numeric
      placement, advanced-settings handoff, and layout switching work.
- [ ] In an actual encounter, the nearest configured number of abilities appear
      only in the separate view. Crossing the native Short boundary does not
      eject them. Completion/cancellation promotes the next event. The original
      list shows only remaining Long entries, without duplicates. No extra sounds.
- [ ] Labels stay single-line; icons/countdown/fill direction follow the native
      horizontal flip. Separate/native borders have equal physical thickness.
- [ ] Pauses/delays/cancellations and end-of-encounter cleanup stay synchronized.
- [ ] Disabling the split restores native Long timers and the divider. Switching
      out of Bars view or disabling the native timeline hides the separate view.

Author's initial screenshots confirmed the first implementation rendered actual
encounter names/icons/countdowns, but exposed wrapped preview labels and styling
differences. The author requested reversing the earlier Long-to-separate split:
nearest events now go separately; remaining Long warnings stay native. The
corrected split, shared borders, no-wrap text and flip matching await live checks.

Source verification: Retail 12.1.5.70961 `EncounterTimelineTimerView.lua` places
the divider before the first `EncounterTimelineTrack.Long` entry.
`EncounterTimelineDocumentation.lua` exposes public ordered IDs and track
membership; spell name/icon fields can be secret and only go to native setters.
Timer duration objects use the native clock, including pauses. No live encounter
confirmation is inferred from mocks or native Edit Mode samples.

The author confirmed the following in game (scope deliberately retained):

- Main, alt and fresh-character setup work, including compatible Rogue features.
- Apply/Discard and native layout switching work, tested on poison reminders.
  The shared transaction path is covered; this does not imply every widget's
  nested state or Custom Utility's group-specific capture was tested separately.
- Advanced settings handoff was tested successfully.
- Totem behavior looked correct with one summoned totem. Multi-totem/pool reuse
  and combat interruption were not explicitly confirmed.
- Whisper behavior and cross-class use work; individual sound-only/timer-edge
  cases below have not all been reported separately.
- Mythic+ bubble countdown works. Reset/zoning/PvP restoration cases remain
  separate from the confirmed normal start countdown.

Later feedback: switching specs mid-edit would require manufacturing an unusual
timing window. It is not required as a local-commit live test; the protective
transaction path remains covered automatically, not claimed live-verified.
Combat did hide all addon controls, but required restarting native Edit Mode;
the only noticed warning was the separate cast-bar warning. That exposed the
missing auto-resume path, now corrected and awaiting a live recheck.

Subsequent author confirmation: combat recovery now works without restarting
native Edit Mode. Custom Utility group Apply/Discard was also tested successfully
(the result had not previously been reported). No additional live checks are
required for this local commit checkpoint. Dismissed-reminder persistence and
the less-common cases below remain explicit release-test gaps.

## Workflow and persistence

- [ ] Full client restart registers both new TOC modules without errors.
- [ ] Esc → Edit Mode shows native-style labeled selections over enabled pilots.
- [ ] Disabled pilots remain disabled and do not display previews.
- [ ] Click each selection: panel is readable, on-screen and above the outline.
- [ ] Apply/Discard are gray while clean; real edits enable them, reverting
      values or saving/discarding disables them. Popup drag/segment selection
      alone does not enable them; Advanced remains available while clean.
- [ ] Advanced options saves pending drafts and opens/expands/scrolls to the
      matching section without hiding previews or selection outlines. Outlines
      stay below settings and cannot capture clicks/drag while it is open.
      Closing settings restores the
      same handles/selection without reopening native Edit Mode. Advanced edits
      persist; combat/native exit/late close must not reopen stale controls.
- [ ] Drag a settings popup by its header; reselecting the element or cycling a
      segment keeps the popup's chosen position. Closing/combat stops its drag.
- [ ] Drag each selection; numeric center-relative X/Y agrees with the result.
- [ ] Editing appearance resizes the selection and preserves the bar position.
- [ ] Apply BetterUI saves the current pilots; exit/reload retains those edits.
- [ ] Discard edits restores original appearance and positions, including fields
      that were previously unset and nested segment-size/order tables.
- [ ] Exit without Apply rolls back drafts. Reload/logout without Apply does too.
- [ ] Saving a native layout also commits current BetterUI drafts.
- [ ] Selecting a Blizzard system closes the BetterUI panel.
- [ ] Entering combat while dragging closes selections/panels and clears focus.
      Preview cleanup is immediate; deferred module restoration completes on
      combat exit. If native Edit Mode is still active, addon selection handles
      resume without a restart, dragging or reopening settings popups. If the
      native session closed, no editing controls reopen.
- [ ] Repeated opens and toggling enabled pilots do not duplicate controls.
- [ ] Blocked entry reports once per combat; interruption reports closure and
      discarded drafts once in chat and on-screen even if chat is faded, without
      repeating on native exit notifications.

## Pilot specifics

- [ ] Performance: cycle selected segment, enable/disable it, adjust its font,
      Earlier/Later order, color, orientation, padding and spacing. Whole-string
      typography and stable segment widths remain intact.
- [ ] Spell History: empty slots preview despite content filters; exit restores
      normal recording visibility. Actual casts/expiration are not fake entries.
- [ ] Spell History recording checkboxes (including World) work in the popup;
      Discard restores them without destroying real history during preview.
- [ ] Performance refresh interval edits and Discard restore sampling correctly.
- [ ] General Utility tracker toggles work; disabling both keeps a selectable
      empty placement outline while editing and hides the row afterward.
- [ ] General Utility: unavailable tracker slots preview, actual active buffs
      remain native. Size/spacing update; exit removes only preview artwork.
- [ ] Legacy unlock preferences are preserved but no longer expose gameplay
      dragging/handles for these three pilots.
- [ ] Existing hover settings reveal the pilots during Edit Mode and resume
      afterwards; ready checks and combat visibility remain correct.
- [ ] Custom Utility: each enabled group has an independent selection, including
      empty groups; size/spacing/columns/position Apply and Discard independently
      from tracking definitions. Reordering groups preserves stable identities.
- [ ] Adding/removing groups while editing updates selections without duplicates.
- [ ] Spec change cancels the old-spec draft before snapshot/profile activation;
      reopen Edit Mode and verify the new spec's own positions and contents.
- [ ] Skyriding: static on-foot preview adds no flight polling; exit hides it on
      foot and restores live Vigor, speed and native charge rendering on mounts.
- [ ] Pull: static Edit Mode preview produces no sounds/timer/timeline events.
- [ ] M+ preparation: white 10-to-1 replaces classic gold; native sounds/timing
      remain, no duplicate ticks/timeline, normal pulls still show only 5-to-1.
- [ ] M+ stop/reset/zoning and disabling the style restore normal presentation;
      PvP countdowns and private/unreadable timers retain their native behavior.

## Reminder-family live checks

- [ ] Full restart loads EditModeReminders.lua; enabled reminders show previews
      in the world with no missing effects/rules required, without secure clicks.
- [ ] Reminder selections use the same native layer, movable settings popups,
      Advanced handoff/resume and clean/dirty Apply/Discard states as other pilots.
- [ ] Rogue: position/size/spacing save and discard; actual poison warnings and
      secure click phases remain correct after editing and combat exit.
- [ ] Preparation: five slots plus MH/OH labels align with live positions;
      editing does not activate/dismiss a check or rewrite secure item actions.
- [ ] Talent: width/position preview does not clear a dismissed warning; actual
      warnings still obey active-key suppression after leaving Edit Mode.
- [ ] Encounter poison: preview does not consume once-per-visit offers; size and
      spacing match OOC buttons and the combat-only plain notice.
- [ ] Combat immediately hides all preview proxies/handles, without casting or
      moving secure buttons; ordinary runtime visibility resumes safely.
- [ ] Changing specs cancels old Talent/Preparation drafts before activating the
      new profile; rules/items and previously saved positions remain isolated.

## Deliberate scope

- [ ] Totem Frame uses a static shared selection: move/font/square style preview,
      Apply/Discard/Reset and Advanced all work without reviving the old mover.
- [ ] Native Totem alpha/clicks/tooltips/timers restore on editing exit and combat;
      native dismissal and first Totem creation during/after combat still work.
- [ ] Whisper Badge selection appears only with notifications + badge enabled.
      Sound-only alerts show no selection; disabling the badge removes it.
- [ ] Badge move/reset/Apply/Discard survives reload and native layout switches.
      Incoming whispers cannot expire the placement preview; leaving editing
      retains only real notifications still within their original three seconds.

Private tracking retains its existing account/character/spec storage. Portable
appearance is now shared by native Edit Mode layout; BetterUI data remains
outside native layout export strings. See EDIT_MODE_PROFILES_VALIDATION.md.
Apply BetterUI is provided because changing only an addon frame does not mark a
Blizzard layout dirty or enable Blizzard's Save button. Closing Edit Mode without
applying restores the last applied snapshot. Grid snapping and native undo-stack
integration are not supplied in this pilot. Editing uses addon-owned selection
and dialog widgets, not registration in native protected system/layout tables.

No live validation is implied by Lua/mocked tests. No new gameplay polling is
added by the editor.
