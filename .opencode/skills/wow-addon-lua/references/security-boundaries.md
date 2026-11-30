# Security boundaries and taint investigation

## Four separate questions

| Boundary | What to establish | What does not establish it |
| --- | --- | --- |
| Combat protection | Is this mutation permitted on this frame/secure hierarchy now? | Out-of-combat creation alone |
| Taint | Which write, caller, argument, or captured value contaminated execution? | The final blamed function or addon name alone |
| Secret values | Can this exact operation consume a restricted value from addon execution? | A normal-looking type or successful public-state test |
| Forbidden objects/tables | Is this object/subtree accessible to addon Lua? | `issecretvalue(...) == false`, or an accessible parent |

Do not enumerate potentially forbidden `buffs`/`debuffs` tables or call frame
methods merely to identify a forbidden nameplate. Use a proven public ownership
field/registry, or leave the object alone. `pcall` can catch some access failures;
it neither declassifies data nor makes a protected action permitted.

## Opaque data paths

Never compare, index with, concatenate, branch on, or perform Lua arithmetic on
potentially secret values. Do not cache secret texture/atlas assets and later
round-trip them through an unpermitted setter. Preserve the current native
presentation or use a known public restoration asset when a snapshot is unsafe.

Native duration objects and permitted formatters/setters can accept opaque data
without Lua inspecting it. In the verified build, `FontString:SetFormattedText`
and `Region:SetVertexColorFromBoolean` explicitly accept secret inputs in tainted
execution. Numeric `Curve:Evaluate` does **not**. Verify each API independently;
method names and generic wrappers do not broaden its contract.

## Secure actions

- Create/configure secure action buttons and their protected hierarchy out of
  combat. A plain visual mirror is appropriate for combat-time notifications;
  changing the secure button isn't.
- Registration must support the client's key-down/key-up preference. Test actual
  click phases; losing `AnyDown`/`AnyUp` coverage has broken otherwise valid buttons.
- Restrict combat mutations based on the real frame/API, not a blanket ban on all
  UI updates. Overdeferral can leave unprotected pooled visuals stale.
- Hooks and delayed callbacks have addon privileges. `hooksecurefunc` preserves
  the native target; it does not make the callback or callback-created closures
  untainted. `securecallfunction` is not a universal taint repair.

## Investigating a blamed native comparison

The stack locates the failure, not necessarily the originating write. Preserve
the exact build, event sequence, loaded modules, active profile, and ordinary
user actions. A zero-insecure-fields diagnostic does not clear function upvalues
or argument/callback taint. A secure native caller can still receive a tainted
closure. Don't "fix" its secret comparison, suppress the error, or patch globals.

Isolation must change one dimension at a time: loaded code versus enabled state,
and addon-driven entry versus native user entry. Repeat under a fresh UI session
when permanent hooks or earlier writes could survive toggling; use a full client
restart when testing changed manifests or client-cached resources. Check profile
activation cannot silently re-enable the supposedly excluded feature.

Choose a discriminating experiment, not a sequence of speculative fixes. Do not
require irreversible/moderated actions (such as reporting a player) merely to
obtain a trace. Do not enable verbose logging by default; honor project incident
constraints and known client instability. When evidence is insufficient, record
the precise unresolved boundary and stop claiming a root cause.
