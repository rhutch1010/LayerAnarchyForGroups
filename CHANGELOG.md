# Changelog

## 0.2.1
- Fixed group swap checking `UnitIsGroupLeader("player")` **before** saving the roster or posting any party/raid announcement messages; clicking Swap while not the group leader now flashes `"Not party leader"` without sending chat messages or starting a disband.
- Fixed instance/LFG group error flash being overwritten by `"In a group"`.

## 0.2.0
- Rebased as a standalone GPL-3.0 fork of **Layer Anarchy** (`v0.2.7` by `srhinos`), retaining all four live WoW Forever layer networks (**LayerSwap / Bulo / Forever Simple Layer**, **VoidNet**, **Forever Layer Hop**, and **AutoLayer**), exact minimalist HUD/box UI, `/1`-safe 10-second delayed channel management, and Forever `SmartNavigation` / ConsolePort controller support.
- Added **`GroupSwap.lua`**: clicking **Swap** (or a specific Layer) while in a party or raid now snapshots all member names into `LayerAnarchyGroupsDB`, optionally announces in `/p` or `/ra`, disbands cleanly (2-person `LeaveParty` or leader step-by-step `UninviteUnit`), runs Layer Anarchy's full multi-network swap engine, and re-invites everyone back (with staggered auto-invite, one-click **Re-invite** retries, raid conversion via **To Raid**, and `/reload` persistence).
- Added native Blizzard Settings menu integration (**Options → AddOns → Layer Anarchy Groups**), Minimap Addon Compartment support, `/lag fixchat` channel repair, and conflict detection for the original `LayerAnarchy` addon.
