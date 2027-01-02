# Changelog

## 0.2.4
- **Code quality cleanup (WoW Forever native APIs):** Removed 7 deprecated legacy global fallbacks (`InviteUnit`, `ConvertToRaid`, `SendChatMessage`, `LeaveParty`, `UninviteUnit`) in `GroupSwap.lua` so all party/chat actions call the modern WoW Forever `C_PartyInfo.*` and `C_ChatInfo.*` APIs directly.
- Removed unused `Libs/LibStub/tests/` files from the repository.

## 0.2.3
- **Added Pre-Swap Safety Checks (enabled by default):** Before disbanding a group, `LayerAnarchyGroups` now scans for conditions that commonly cause pull-backs or failed phasing — you in combat, or any teammate **offline**, **in combat**, **dead/ghost** (ignoring Hunter Feign Death), **on a flight path**, or **in another zone**.
- If any hazard is detected, the first click shows an amber warning in the widget (`<Name>: <reason>` / `<N> busy: ...`) with a 6-second **Swap anyway** confirmation (plus a **Cancel** button) and prints the full list to chat without disbanding or announcing. Clicking **Swap anyway** within 6 seconds overrides the warning and proceeds normally.
- Added **Pre-swap safety check** toggle to both the widget's gear Options drawer and Blizzard Settings (**Options → AddOns → Layer Anarchy Groups**).
- Added [docs/ROADMAP.md](docs/ROADMAP.md) tracking future upgrade ideas.

## 0.2.2
- **Fixed LayerSwap finding 0 hosts after group disband:** `C_FriendList.SendWho` requires a hardware click, so starting the swap from an async `GROUP_LEFT` timer caused LayerSwap's zone `/who` lookup to fail. `GroupSwap` now pre-warms `LA.Who()` directly inside your Swap/Kick click so `Net_LayerSwap` immediately hits its 10-second `/who` cache and asks all live hosts in your zone.
- Ensured `Net_LayerSwap` still offers the **Search more** button if `/who` is ever on cooldown or returns empty.

## 0.2.1
- Fixed group swap checking `UnitIsGroupLeader("player")` **before** saving the roster or posting any party/raid announcement messages; clicking Swap while not the group leader now flashes `"Not party leader"` without sending chat messages or starting a disband.
- Fixed instance/LFG group error flash being overwritten by `"In a group"`.

## 0.2.0
- Rebased as a standalone GPL-3.0 fork of **Layer Anarchy** (`v0.2.7` by `srhinos`), retaining all four live WoW Forever layer networks (**LayerSwap / Bulo / Forever Simple Layer**, **VoidNet**, **Forever Layer Hop**, and **AutoLayer**), exact minimalist HUD/box UI, `/1`-safe 10-second delayed channel management, and Forever `SmartNavigation` / ConsolePort controller support.
- Added **`GroupSwap.lua`**: clicking **Swap** (or a specific Layer) while in a party or raid now snapshots all member names into `LayerAnarchyGroupsDB`, optionally announces in `/p` or `/ra`, disbands cleanly (2-person `LeaveParty` or leader step-by-step `UninviteUnit`), runs Layer Anarchy's full multi-network swap engine, and re-invites everyone back (with staggered auto-invite, one-click **Re-invite** retries, raid conversion via **To Raid**, and `/reload` persistence).
- Added native Blizzard Settings menu integration (**Options → AddOns → Layer Anarchy Groups**), Minimap Addon Compartment support, `/lag fixchat` channel repair, and conflict detection for the original `LayerAnarchy` addon.
