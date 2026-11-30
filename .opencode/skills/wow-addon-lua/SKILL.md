---
name: wow-addon-lua
description: Develop and debug WoW Retail addon Lua involving Blizzard frames, combat lockdown, taint, secret values, native aura rendering, pooled UI, secure buttons, or multilingual fonts. Use for runtime/API correctness; use wow-addon-performance for CPU, hitch, or leak analysis.
---

# WoW addon runtime correctness

WoW has several independent boundaries: combat protection, execution/data taint,
secret values, and forbidden objects. Passing one does not imply passing another.
Standalone Lua tests cannot reproduce the native security or rendering engines.

## Invariants

- Verify APIs against the **installed product and build**, not a similarly named
  client or a moving upstream branch. Generated API annotations and native
  callers matter as much as the signature.
- Keep addon bookkeeping outside Blizzard-owned objects. A secure post-hook
  observes a call; it does not grant its callback secure privileges.
- Restricted data can flow directly to an explicitly permitted native renderer.
  Do not inspect it to choose Lua control flow or read the rendered result back
  as an information channel. Unknown is not zero, absent, or ready.
- A region exported to a secure aura renderer can make its whole subtree
  inaccessible. Controls needed later must remain outside that subtree.
- Protected actions require native secure machinery and a real hardware event.
  Combat deferral does not repair taint already introduced out of combat.
- Deferred work must belong to the current feature, identity, and session.
  Pool release, disable, spec changes, and cancellation invalidate stale work.

## Load only the relevant reference

| Task | Reference |
| --- | --- |
| Check a version-sensitive claim or source provenance | [API verification](references/api-verification.md) |
| Taint error, secret operation, forbidden access, secure click | [Security boundaries](references/security-boundaries.md) |
| Aura filters, buff presence/duration/count, secure export | [Native aura rendering](references/native-auras.md) |
| Pooled frames, restoration, fonts, opacity, event lifecycle | [Presentation and lifecycle](references/presentation-lifecycle.md) |

Project architecture, storage keys, test commands, and local incident safeguards
belong in the repository's `AGENTS.md`, not in this reusable skill.

## Completion evidence

For the changed boundary, distinguish source-verified behavior, simulated
regressions, and live confirmation. Check initialization, reuse, disable/restore,
and the applicable combat/restriction transition. A failing mock before the fix
is evidence for the modeled mechanism, not proof of a native taint root cause.
State remaining uncertainty instead of compensating with speculative hooks.
