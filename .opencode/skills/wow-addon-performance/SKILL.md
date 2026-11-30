---
name: wow-addon-performance
description: Investigate WoW addon CPU percentages, frame-time spikes, callback storms, idle polling, memory growth, and profiling recordings. Use for measured optimization or leak analysis, including distinguishing synthetic call reductions from in-game CPU savings.
---

# WoW addon performance evidence

Optimize a demonstrated cost without weakening native lifecycle, pooling,
restriction, or restoration behavior. A high addon-time share, an allocated
frame, or an `OnUpdate` callback is not by itself evidence of a defect.

## Required distinctions

- **Cost:** elapsed-time CPU percentage, addon-time share, ms/frame, ms/second,
  maximum callback, and whole-frame threshold counts are different metrics.
- **Scope:** idle city, normal hovering, trash combat, bosses, and editor work
  have different event rates. Character/build/feature sets define the comparison.
- **Attribution:** inclusive time contains child time. Largest individual
  callbacks don't explain or rule out an aggregate >10 ms addon frame.
- **Growth:** bounded frame caches and retained unexpired identities aren't
  automatically leaks. Repeated equal lifecycle cycles must demonstrate growth.

Read [measurement and lifecycle checks](references/measurement.md) when
interpreting recordings, adding probes, or evaluating an optimization.

## Recurring high-value targets

| Pattern | Invariant to preserve while reducing work |
| --- | --- |
| One cosmetic change scans every native pool | Item repair is targeted; acquisition/reuse still discovers new items |
| Coverage/count repaint also restyles/rebinds | Data repaint stays separate from discovery/layout |
| Many displays query identical cooldown state | One authoritative snapshot per coalesced update; no stale source selection |
| Settled hover runs full logic every rendered frame | Scan while settled, animate every frame only during fades; honor deadlines |
| Forced-visible/absent rules traverse hidden children | Restore once/park safely; resume on actual eligibility/session changes |
| Editor rebuilds while hidden or in combat | View work stops; live tracking continues independently |

Don't replace a proven safe visibility poll with a native script hook solely to
improve callback counts. Security correctness belongs to `wow-addon-lua`.

## Completion criteria

Keep a reproducible pre-change operation count or capture, the changed workload,
and a post-change result. Test the lifecycle that previously required the work.
Report synthetic reductions separately from live savings, identify uncovered
paths and probe overhead, and stop tuning when likely benefit no longer warrants
complexity. Rare hitches justify targeted attribution, not a broad rewrite.
