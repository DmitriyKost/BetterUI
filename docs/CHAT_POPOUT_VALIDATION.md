# Pop-out whisper validation

Automated fixtures cover dynamic ChatFrame11+ discovery, duplicate registration,
character/Battle.net types, pooled reuse/retargeting, public-to-secret titles,
restricted pool state, forbidden frames, shared message/input font selection,
native text sizes, restricted-font fallback, no live font restoration,
closed and unsupported temporary windows, docking, unread/conversation artwork,
combat deferral, and unified toggle/reload behavior. They do not prove live taint
safety, native rendering, message delivery, or freedom from client freezes.

Author confirmation after the input-font correction: chat input is fixed.
This confirms the reported font/glyph symptom, not every pop-out lifecycle case
below, and does not resolve the separate report-sender `lineID` taint.

## In-game checks

1. Reload with **Style chat windows** off. Permanent chat and pop-outs should
   both retain native appearance.
2. Enable **Style chat windows** under `/bui` -> Frames & Visuals -> Chat. Both
   inline and pop-out modes are supported automatically. Use the game's own
   pop-out whisper mode; BetterUI must not change this mode for you.
3. Exchange both incoming and outgoing character and Battle.net whispers. Verify
   delivery, recipient, purple/native message colors, links, input focus, Enter,
   Escape, and unread flashing. Test a non-Latin character name if available.
4. Open two conversations. Close one, open another, and return to the first.
   Labels and conversation icons must match the current recipient without old
   text, doubled headers, blank panels, or duplicate messages.
5. Dock/undock, move, resize, switch tabs, minimize/restore, and scroll the tab
   dock. Headers must follow and clip correctly; native close controls work.
6. Receive/open a new whisper during combat. Message delivery remains immediate;
   newly created window styling waits for combat exit. Existing windows remain
   usable. Close a whisper in combat and check for orphan header labels.
7. Change BetterUI's chat font and the native chat text size. Permanent and
   temporary chat use the selected font and native message sizes/alignment;
   input size follows its message pane. Check mixed Latin/Cyrillic input.
   Close/reuse conversations and verify sizes do not accumulate or revert.
8. Turn **Style chat windows** off with conversations open. This intentionally
   reloads the UI, safely restoring native appearance in all windows. Verify the
   disabled preference survives. Enable it again and verify existing/new
   conversations use the selected font.
9. Switch the game's whisper mode between inline and pop-out. BetterUI should
   support either without requiring another styling preference or changing routing.

If a regression occurs, record which step and whether it involved character or
Battle.net whispers, combat, docking, or a reused conversation. Do not repeatedly
trigger a client freeze to obtain a Lua error report.
