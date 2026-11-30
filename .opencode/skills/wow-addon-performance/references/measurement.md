# Measurement and lifecycle checks

## Recording interpretation

Use only the requested character/recent interval. A SavedVariables file's write
time is not each embedded recording's date. Uptime, append order, missing frame
counts, and absent revision metadata constrain the conclusions you can draw.

- Weighted ms/frame = total measured addon milliseconds / total recorded frames.
  Don't average per-run averages with different frame counts equally.
- `x ms/second` is approximately `x / 10` percent of elapsed time: 8 ms/sec ≈ 0.8%.
  This is not addon-time share, GPU load, nor proof of an FPS improvement.
- Report >5/>10/>50 ms threshold counters and their frame/time denominators.
  They describe addon work per game frame, not necessarily one slow callback.
- Sampled peaks can miss threshold events. Do not "correct" counters to agree
  with incomplete peaks or infer event timestamps that were never recorded.
- To localize boss versus non-boss cost, subtract only compatible snapshots with
  matching run boundaries. Non-boss includes movement, downtime, UI, and trash.

The verified Retail source exposes both older cumulative APIs in
`Blizzard_APIDocumentationGenerated/PerformanceDocumentation.lua` and metrics in
`AddOnProfilerDocumentation.lua`. Inspect the actual collector's interpretation
and fields; don't assume script profiling configuration, units, or metric meaning
from an addon label. These anchors were checked at Blizzard source mirror commit
[`ab5cb850a3f65e742959e379c4689353a2f4549f`](https://github.com/Gethe/wow-ui-source/tree/ab5cb850a3f65e742959e379c4689353a2f4549f)
(Retail 12.1.5.70961); recheck after upgrades.

## Bounded attribution

Temporary wrappers should touch addon-owned callbacks only, use a monotonic
timer, preserve arguments/returns/errors, and restore originals after a bounded
capture even when stopped/replaced. Don't overwrite a callback replaced normally
during capture. Inactive probes should do no recurring work. Remove them when
their investigation is complete.

Measure self versus inclusive costs with a nesting stack; don't sum parents and
children. Adding child probes changes overhead, so captures with different probe
sets aren't a clean A/B comparison. Record scene, FPS, interactions, and feature
set. Normal hovering is a legitimate workload; don't call it fully idle.

Group labels should follow actual user-defined groups, including mixed members.
An absent/always-visible group's timing row may measure only an eligibility guard;
verify traversals and API calls before deciding it still does expensive work.

An aggregate hitch investigation needs threshold deltas or correlated expensive
frame records during the capture. A 2 ms maximum callback neither proves nor
disproves a >10 ms frame composed of several callbacks or uncovered/native work.

## Lifecycle costs and leak evidence

Count meaningful work: pool enumerations, queries, setter writes, allocations,
registered listeners, pending timers. "Callback still runs" isn't sufficient
when it has become a cheap guard. Global cooldown/aura events require filtering
before expensive work; don't lose the retry signal for late identity/regions.

For suspected growth, repeat equivalent open/close, acquire/release, spec switch,
or enable/disable cycles and compare retained objects/listeners/timers after
settling. Distinguish a high-water cache from monotonically growing per-cycle
state, GC fluctuations, deferred cleanup, and intentional unexpired GUID data.

Avoid overlapping refresh layers: native acquisition, data update, and setup may
already invoke one another. Coalesce equivalent work but preserve initial load,
public/restricted transitions, pooled identity changes, combat exit, and hidden
frame recovery. Unrelated unit events and deaths shouldn't invalidate all models.

End with the actual measured reduction, lifecycle coverage, unresolved attribution,
and whether another experiment is worth the complexity. No claim of "leak-free"
or "hitch-free" from a short callback capture or passing mock suite.
