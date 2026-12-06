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

### Independent Tracked Buffs (new; pending live validation)

Expiration-based glow conditions were explicitly abandoned by the author; they
are no longer a deferred feature plan. Active/minimum-stack conditions remain.

Latest author feedback: alignment/group behavior works in a limited live check,
but was explicitly not thoroughly tested. Author approved the local commit and
plans further testing later. The broader combat/rendering and mode/format matrix
below remains open; this is not full release validation.

Author reported a catalogue-open error for category `-2` and rejected the initial
editor's visual/interaction mismatch. `HiddenPassive` is a settings pseudo-category,
not an accepted GetCooldownViewerCategorySet argument. The fixture now uses the
real enum values and rejects pseudo-categories (failed before the query correction).
Queries use TrackedBuff/TrackedBar with allowUnlearned, like the native provider.

The manager was rebuilt to match Custom Utility's 960-wide two-column icon boards,
314-wide scrolling inspector, selected-icon border, sliders, checkboxes and native
radio menus. Picker rows are virtualized and scroll beyond seven results. Drag
supports reorder/transfers, duplicate/full rejection, clipped-viewport cancellation
and close/combat cleanup. Tests cover controls/menus, linked metadata on picker add,
scroll reuse, transfer/cancel, selected-group cached reopen and small-screen fit.
Slider bursts coalesce native-provider rebuilds, commit on mouse release, and
cancel queued changes when the view closes or enters combat; the fixture counts
actual provider builds for this behavior rather than claiming in-game CPU savings.
The revised appearance still needs live confirmation.

Later author feedback found generic `5 s` duration text without tenths and a
repeated nil RemoveAuraGroup call during Edit Mode column changes. That method
does not exist on the public CustomAuraContainer API. The fixture removed the
invented method and reproduced the exact failure before the correction. Refresh
now uses SetAuraGroupEnabled and SetAuraGroupLayout, caching immutable native
renderer variants for reuse without editing exported descendants. Columns/spacing
changes reuse the existing artwork; format round trips reuse earlier providers.
DurationText uses one native NumericRuleFormatter shared by icons/bars, with
suffix-free tenths below ten, whole seconds, and compact minute/hour/day labels.
Modeled formatter samples and API/layout reuse pass; live recheck pending.

Author next reported `StartMoving(): Frame is not movable` on the tracked-buff
selection. Its addon-owned host lacked SetMovable(true); host creation now sets
that flag. The fixture rejects StartMoving on non-movable frames, reproduced the
error before the correction, and verifies moving/stopping/saving the host position.
Live drag recheck pending.

Author subsequently reported thick live borders and a 16-column setting appearing
as two columns while the preview stayed in one row. Source tracing of
AnchorUtil.ApplyFlowLayout found that trailing elementSpacing carries between
groups; setting both elementSpacing and groupSpacing doubled each inter-buff gap.
For three configured buffs, that makes the third wrap despite 16 columns. Each
one-buff group now has zero element spacing and uses group spacing once. Live and
preview artwork share a one-physical-pixel inset/crop helper instead of applying
the shared four-pixel optional icon border only to live regions.

The fixture models the native cross-group spacing/wrapping boundary using actual
registered layouts, covering three/16 configured buffs at 16 columns, two-column
wraps, absent-buff compaction, renderer reuse after saved-order swaps, matching
preview positions and the live/preview one-pixel edge. Final native rendering and
sorting still require live confirmation; this does not model the taint engine.

Follow-up author feedback found the one-pixel edge too thin. The shared live and
preview inset is now two physical pixels; the fixture verifies both use that
width. Final border appearance remains pending live confirmation.

The author requested a slightly thicker edge again, now three physical pixels,
and whole-group opacity. Manager/Edit Mode expose Group opacity (%) from 0–100;
the addon-owned host controls alpha for artwork, bars, text, glow and previews,
without touching exported descendants or rebuilding aura providers. Regression
coverage verifies default/full, zero, appearance undo and manager/live application.
The inspector content and picker offsets include the new slider. Live check pending.

Alignment/fixed-position request: manager now provides Left/Center/Right alignment
and Fixed positions (keep empty slots), defaulting to the existing left/compact
behavior. Compact mode anchors native live bounds to the matching addon-owned
root edge/center, without inspecting native secret geometry or aura visibility.
Fixed mode uses public AddAuraSlot/SetAuraSlotEnabled; positions are set during
initialization before native export and returned forbidden buttons are discarded.
Compact groups and fixed slots are mutually disabled when switching mode; cached
variants are reused on round trips. Appearance undo includes alignment/fixed state.

Fixtures verify menu selection, modeled two-buff left/center/right anchoring,
saved slot positions/order, compact/fixed round-trip reuse, a right-aligned partial
fixed row matching preview, appearance undo, and per-character reload persistence
including explicit false. Live check remains pending for actual buff appearance/
removal in combat under all alignments and fixed/compact modes.

Source checked against the installed 12.1.7 API/source: CustomAuraContainer groups
own dynamic layout; CustomAuraButton owns icon, duration bar/text/cooldown and
application count. Minimum-stack glow uses native SetApplicationBar; pulse uses
native aura-shown animations. All descendants are constructed before export, with
later enable/preview gates outside exported subtrees. No raw aura queries/readback.

The fixture forbids entire initialized aura-button subtrees, verifies icon/bar
setup, stack threshold, stable refresh/position reuse, non-actionable Edit Mode
previews, appearance-only undo and manager Escape/combat closure. Character-storage
coverage verifies rules remain local and survive reload. Mocks do not establish
native taint safety or final appearance.

- [ ] Full client restart, enable Tracked Buffs and add two groups; select icons
      for one and bars for another. Add buffs through CDM search and verify names,
      linked aura identities, countdown, stacks and compact layout during gameplay.
- [ ] Active glow and minimum-stack glow (e.g. Opportunity at six) appear at the
      correct times; color/pulse choices apply and stop on aura removal.
- [ ] Edit Mode placement/appearance, Advanced handoff, Escape and saved reopen
      work across both formats. No exported-subtree/secret-value errors in combat.
- [ ] Removed/disabled groups stop rendering. Re-enable, reload and spec changes
      retain character-owned lists without modifying Blizzard's tracked buffs.

### Custom Utility manager handoff and unavailable spells (pending live check)

Author subsequently confirmed using the updated manager to customize layouts
without issues. Unavailable talent icon restoration was not separately described.

- [ ] A group's Advanced options opens the manager directly, selecting and
      scrolling to that stable group ID on first open and cached reopen.
- [ ] Manager open during Edit Mode preserves previews and suppresses native/addon
      outlines and the grid. Escape/close returns to the selected group; manager
      edits remain committed. Nested BetterUI settings/manager windows keep the
      session suppressed until both close, regardless of closing order.
- [ ] Combat closes the manager and cancels focus/drag without reopening it on
      recovery. Native Edit Mode exit followed by manager close cannot revive it.
- [ ] Removing Shiv/Gouge (or another configured talent spell) hides its live icon
      and closes the gap. Relearning restores its saved order. The manager retains
      all saved entries. An entirely unavailable group hides outside Edit Mode.

Automated coverage runs the actual manager for initial/cached group selection,
scrolling, Escape forwarding/close notification and combat closure. Shared editor
fixtures cover nested window order, draft commit/manager appearance persistence,
native exit and combat recovery. Availability cases cover learn/unlearn events,
unknown/secret results, known overrides, all-hidden groups and reused-slot pulse
cleanup; none constitutes live native security/rendering validation.

### Advanced outline suppression (confirmed); compact-party taint recheck pending

The author reported repeated `CompactUnitFrame.lua:1205` secret `maxHealth`
comparisons from the native `OnUpdate`, attributed to BetterUI. Installed Retail
12.1.7.71263 matches source revision `7e9910727`. Source tracing found the new
Advanced hide/lock/show handoff writes native `editModeLockState` and invokes
`AccountSettings:OnEditModeEnter/Exit`, rebuilding compact-party previews; native
dirty-state processing installs `CompactUnitFrame_OnUpdate`. The later error
stack alone does not prove which earlier write contaminated that execution.

The correction removes addon calls to those lifecycle methods. Advanced now
snapshots only native selection-region alpha/mouse state externally, suppresses
those regions cosmetically, and restores them on close/exit (after combat when
necessary). Discovery uses the public system lookup, never the protected registry
table. Native settings/CDM suppression remains observed through secure post-hooks.
The fixture rejects native lock/show calls (failed before the correction), rejects
registry-table reads, and covers appearance restoration, nested native suppression,
native exit and combat recovery. This models the boundary, not the taint engine.

Later author feedback: regular native Advanced options (CDM/boss warnings) still
left BetterUI outlines visible. The observer-registration callback incorrectly
required the separate activation callback to run first; Blizzard's callback table
is keyed by owner and provides no registration-order guarantee. Registration now
works before activation. Reversed-order dispatch reproduced the missing suppression
before the correction; the live CDM/boss-options recheck remains pending.

Latest author feedback confirms the Advanced-window behavior works after the grid
correction, and approves the local commit. The compact-party secret-health error,
nested-window ordering and disabled-grid edge case were not separately reconfirmed.

- [ ] After `/reload`, open/close BetterUI Advanced from native Edit Mode with
      compact party previews, then leave Edit Mode and use normal party frames;
      no new `maxHealth` errors. Native/addon outlines hide while Advanced is open
      and restore on close without losing previews/settings.
- [ ] Native CDM/settings menus still suppress BetterUI outlines and restore them
      on native return; Advanced close cannot override a nested native editor.
- [ ] Escape in BetterUI Advanced settings closes the settings window and returns
      to the active selection session, rather than also exiting native Edit Mode.
      The standalone window consumes Escape and emits the same SettingsClosed
      callback as its close button; other keys propagate. Keyboard propagation and
      close notification are covered by the standalone fixture; live check pending.
- [ ] An enabled native grid disappears alongside outlines in BetterUI Advanced
      and returns on close; a disabled grid remains disabled. Grid suppression uses
      alpha only, without invoking native grid setup/teardown or changing settings.
      The fixture covers restoration on close/exit/combat and a disabled grid.

### Upcoming Boss Abilities (new; pending live confirmation)

Author reported warning flashes between the original and separate frames on boss
kill, and requested removal of the old upcoming divider. Installed/source build
12.1.7.71263 (`7e9910727`) confirms terminal event frames stay alive for outro
animations after leaving the live sorted API list, and release callbacks precede
pool Reset/Hide. Masks now persist through those intervals; acquisition reclassifies
frames synchronously before their intro. Removal/state changes refresh addon rows
synchronously, and view deactivation invalidates queued refreshes until activation.
This changes presentation only, without invoking native layout or animation methods.

The divider's native show animation can commit final frame alpha without passing
through a Lua SetAlpha hook. The first vertex-alpha attempt also failed live: the
author confirmed the thin gray line remained visible. That attempt was replaced
with direct cosmetic Line hiding and Show/SetShown observations; native AnimateHide
intent is remembered even if it returns early on an already-suppressed line.
Native color, layout and animation lifecycle remain untouched. Disable restores
the latest requested visibility rather than force-showing a natively hidden line.

The strengthened fixture checks actual shown state against Show/SetShown/animation
alpha requests and visibility restoration, plus detached outro frames,
release-before-hide, pooled acquisition, stale deactivation queues, reactivation
and empty-list boss-kill cleanup. These pass; actual encounter cleanup and the
revised direct-hide approach remain pending live confirmation.

Latest author feedback confirms the gray divider is now hidden correctly and
approves the fix commit. Boss-kill cross-frame flash cleanup was not separately
reconfirmed; the encounter-cleanup validation gap remains open.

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
      matching section without hiding previews. Native and BetterUI selection
      outlines are suppressed and cannot capture clicks/drag while it is open.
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

- [ ] Full restart loads Modules/EditMode/EditModeReminders.lua; enabled reminders show previews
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
