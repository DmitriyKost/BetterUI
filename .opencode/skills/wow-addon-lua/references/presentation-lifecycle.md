# Presentation and lifecycle failure patterns

## Ownership and restoration

Store snapshots, guards, identity, and hook state in external weak-key tables,
not native control fields. Restore only what the addon changed. Inaccessible
snapshots cannot be safely reused; known public defaults or a subsequent native
refresh may be the only correct restoration path.

Lua's `_` is an ordinary variable, not a discard operator. Multi-return captures
must declare it local too; a stray discard assignment can taint the global `_`.

A disabled startup path must not install the very hooks being isolated or scan
all native frames for cleanup. Disable active work before restoration so its own
hooks cannot undo restoration. Treat hooks as permanent for the UI session;
timers and callbacks need explicit cancellation/ownership guards as applicable.

## Pooled frames

Native mixin methods are copied onto instances; hooking a mixin table after
creation may miss existing frames. Use supported acquisition/data signals or
actual instance observations. Frame acquisition can precede final identity or
countdown-region creation: attach independent visuals first and bind late
regions when available, without demanding a reload.

Track decorated frames beyond the active pool so released instances don't keep
stale addon artwork. Revalidate spell/unit/slot identity on reuse. A cached anchor
equal to the last addon-applied point does not prove it is still addon-owned:
native layout can legitimately write that same point for a different slot.

Native layout/dirty/update calls may execute restricted logic, even out of
combat. Presentation hooks should not inject synthetic blocks or mutate native
layout tables merely to allocate room. Prefer existing geometry or addon-owned
sibling presentation, preserving native click bounds and anchor authority.

## Fonts and restricted rendering

Use cached FontObjects/families for repeated typography, including all required
alphabets. `GetFont()` returns multiple values: Boolean expressions and assignment
wrappers can collapse them. `SetFontObject` plus local `SetTextHeight` or scale can
produce different alphabet heights; normalize family members when uniform sizing
is required. Set a font before setting text, even on a new empty placeholder.

An EditBox may select glyphs differently from a message FontString. Matching a
family in a mock proves assignment, not live Cyrillic/CJK rendering. Keep font
fallback, native size, local scale, alignment, and rendering flags separate.
Don't inspect typed text, recipients, or secret labels to decide typography.

## Alpha, geometry, and layering

- `SetVertexColor(r,g,b)` can reset alpha. Native animation or setters can undo a
  one-time alpha change. Region `ignoreParentAlpha` flags can defeat parent fades.
- Prefer actual parent-alpha inheritance for child highlights that support it.
  Keep necessary setter corrections narrow and guarded against feedback loops.
- Read back native alpha when tracking applied values: quantization makes exact
  comparison to the requested value unreliable and can collapse a fade baseline.
- Hit-test sets and fade sets need not be the same; controls can extend outside
  parent bounds. Deduplicate objects appearing in both.
- Draw layer and frame strata/level solve different problems. FontStrings can
  outrank texture sublevels in a layer. Match native selection/template layering;
  editor controls and manager windows need a deliberate hierarchy above it.
- Native minimap markers and chat tab labels may ignore ancestor alpha. Preserve
  their documented behavior through targeted handling, not broader visibility or
  input changes on protected owners.

## Completion cases

Exercise the relevant transitions: clean disabled startup; enable; native refresh;
release/reacquire under a new identity; combat entry/exit; disable restoration;
reopen without unbounded allocations. For editors include draft rollback,
advanced-window handoff, native session exit, and combat resume. Reopening handles
must never resume a drag or reopen settings automatically.
