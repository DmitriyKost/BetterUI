# Shared native-layout appearance: live checks

Binding shares appearance plus a compatible positive enable list; automated simulation is not a live
taint/geometry validation. Full restart is needed for Modules/EditMode/EditModeProfiles.lua.

- [ ] Current character retains its look on first unbound-layout use.
- [ ] Apply an appearance edit; restart/log another character and select the
      same account-wide native layout. Positions/dimensions/fonts follow it.
- [ ] Selected class-independent displays enable; same-class tools enable only
      on matching classes. Other local enables are not disabled; saving another
      class retains the first class's selection bucket.
- [ ] Utility spell/item lists, group visibility, talent/poison rules, consumable
      selections and per-spell/class colors remain destination-owned.
- [ ] Switch specs on the destination; geometry follows the selected layout,
      tracking remains spec-specific, and old-spec drafts never cross profiles.
- [ ] Native layout switch loads its own look without requiring reload. Repeat
      while editing and while advanced settings are open; previews/controls
      return to the correct mode with no stale rollback.
- [ ] Choosing from the native dropdown applies immediately, including when the
      next GetLayouts snapshot still reports the old active index; no reopen is
      needed and the later native update does not revert it.
- [ ] Account layout rename preserves the appearance binding. Presets use their
      own identities; same-name character layouts do not cross characters.
- [ ] Combat-time layout update waits for combat exit before applying UI work.
- [ ] Unsaved placement drafts are not published on logout or unrelated setting
      notifications. Apply/Discard/native Save retain their normal meanings.
- [ ] Old copy/import strings still work and update the active shared look.
- [ ] Legacy appearance-only records gain selected features only after updating
      from the configured character; automatic logout does not invent a mask.
- [ ] Configuration → Appearance profiles displays the active name/state.
      Disabling sharing pauses sync; re-enabling loads the selected shared look.
- [ ] Pre-sync backup is retained once per character/spec; using it restores
      presentation for the current shared layout without changing tracking.

All storage is in BetterUI SavedVariables; native layout tables and protected
selection registries are read/observed only. No gameplay poll is introduced.
