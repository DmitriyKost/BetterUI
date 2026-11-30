# API verification and provenance

## Establish the target

Read the client's `.build.info` (or live `GetBuildInfo()`), product flavor, and
the addon's manifest. Interface version alone does not identify a patch build.
Retail, Classic-derived clients, and custom products may expose similar names
with different behavior. A TOC change is not a compatibility port.

Use Blizzard-authored FrameXML and `Blizzard_APIDocumentationGenerated` for:

- Argument/return types and enums.
- `SecretArguments`, forbidden-aspect checks, and access restrictions.
- Actual lifecycle callers and secure/private environment boundaries.
- Templates, hierarchy, draw layers, and native defaults.

The [Gethe source mirror](https://github.com/Gethe/wow-ui-source) is a transport
for Blizzard source, not an independent API authority. Record a matching commit
or tag; don't treat `live`/`main` as a timeless version. Wiki/addon examples are
useful leads, not authority over generated restrictions or observed failures.

## Verified source checkpoint

The following references were checked against **Retail 12.1.5.70961**, source
commit [`ab5cb850a3f65e742959e379c4689353a2f4549f`](https://github.com/Gethe/wow-ui-source/tree/ab5cb850a3f65e742959e379c4689353a2f4549f).
Paths below are relative to that commit's `Interface/AddOns/` directory. They
are lookup anchors, not promises that later builds retain these contracts.

| Contract | Blizzard source anchor |
| --- | --- |
| Indexed aura access has a separate global access gate | `Blizzard_APIDocumentationGenerated/UnitAuraDocumentation.lua`: `GetAuraDataByIndex`, `RequiresUnitAuraAccess` |
| Per-aura secrecy predicates | `Blizzard_APIDocumentationGenerated/SecretPredicateAPIDocumentation.lua` |
| Numeric curve input restrictions | `Blizzard_APIDocumentationGenerated/LuaCurveObjectAPIDocumentation.lua`: `Evaluate`, `AllowedWhenUntainted` |
| Secret Boolean coloring | `Blizzard_APIDocumentationGenerated/SimpleRegionAPIDocumentation.lua`: `SetVertexColorFromBoolean`, `AllowedWhenTainted` |
| Opaque duration formatting | `Blizzard_APIDocumentationGenerated/LuaDurationObjectAPIDocumentation.lua`; `SimpleFontStringAPIDocumentation.lua`: `SetFormattedText` |
| Aura binding, identity filters, export ownership | `Blizzard_AuraContainer/Blizzard_AuraContainer.lua`, `Blizzard_AuraContainerUtil.lua`, `Blizzard_CustomAuraButton.lua` |
| Native Edit Mode callbacks/selection defaults | `Blizzard_EditMode/Shared/EditModeManager.lua`, `EditModeSystemTemplates.xml` |
| Chat secure method wrappers | `Blizzard_SharedXML/ScrollingMessageFrame.lua`: `ScrollingMessageFrameSecureMixin` |
| Report-removal callback chain | `Blizzard_ChatFrameBase/Mainline/FloatingChatFrame.lua`: `FCF_RemoveAllMessagesFromChanSender`; `Blizzard_SharedXML/CircularBuffer.lua`: `RemoveIf` |

Read the declaration **and its caller** before extrapolating. For example,
`ConstSecretAccessor` does not override an argument's `AllowedWhenUntainted`
restriction. A named "secure" method is not permission to replace its caller,
and a private mixin utility is not necessarily an addon-visible global.
