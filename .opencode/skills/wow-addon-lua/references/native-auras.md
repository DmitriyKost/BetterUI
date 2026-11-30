# Native aura rendering under restricted data

## Data access is not rendering permission

Per-aura secrecy, unit access, and identity-filter permission are different gates.
For example, `ShouldUnitAuraIndexBeSecret` does not discharge
`GetAuraDataByIndex`'s separate `RequiresUnitAuraAccess` requirement. An aura
readable at rest may become restricted during combat. Secret/nil/inaccessible
results must not all become "missing".

Prefer a native `CustomAuraContainer` display when the requirement is to show an
icon, count, duration, dispel type, or category without computing on its values.
Addon Lua owns configuration and public context; the native renderer owns the
restricted aura state. No visibility/size/text readback to infer hidden presence.

## Identity filtering (verified build; recheck on upgrade)

`includeSpellIDs` and `excludeSpellIDs` are set-like tables, subject to native
identity permission. NeverSecret identities are exempt. Otherwise:

- Helpful effects on player-controlled/group units are permitted by the native
  special case, including situations where normal assist checks are misleading.
- Friendly harmful and hostile helpful identities are generally restricted.
- Hostile harmful identities are generally permitted.
- When identity filtering is forbidden, an exclusion cannot hide that effect;
  an inclusion rejects it instead of exposing a match result.

Use category filters, native conditions, grouping, sorting, and dispel/stealable
indicators when exact identities are not allowed. Make category groups mutually
exclusive to avoid duplicate icons. Querying a specific spell isn't an exception
to secrecy simply because its numeric ID is public.

## Ownership and lifecycle invariants

- Create/style regions and register native renderers **before export**. The whole
  exported button subtree, including addon-created wrappers, can become forbidden.
  Opacity gates and other controls needed later belong outside it.
- Configure later typography through addon-owned FontObjects/families, not
  renderer-owned text methods. Preserve multilingual alphabet metrics.
- The verified `SetUnit` requires a string. Disable an inactive container with
  `SetEnabled(false)` while retaining its valid binding; never `SetUnit(nil)`.
- Binding to `"target"`/`"focus"` is not a particular unit identity. A token change
  with unchanged filters may need the exposed `UpdateAllAuras()` to clear cached
  icons. Do not generalize that permission to arbitrary native layout methods.
- Full rebuilds may unassign/reassign and hide/show the same aura. Neither a shown
  animation nor an assignment callback proves a new buff or player cast. A
  once-per-action effect needs independent public action identity and deduplication.
- Availability of the Blizzard addon does not expose its private utility tables.
  Check addon/API availability at the supported boundary, not private globals.

## Durations, charges, and fallback displays

Choose the semantic source, not just a spell with a nonzero timer. Parent buffs
may own duration while child stack auras have none; an overridden spell may have
a different cooldown from its base. A held timer need not mean a running cooldown.

Assign a cooldown's authoritative duration **once per refresh**. Setting cooldown
then recharge on the same widget can clear the intended swipe/countdown. Preserve
native GCD/readiness behavior; don't generate ready notifications from GCD-only
transitions or inaccessible charge counts.

If aggregate coverage cannot be read, a cast-based model is a prediction, not a
restriction bypass. Explicitly bound its recipients, expiry, ownership, public
identity cache, and reset semantics; disclose what isn't modeled.
