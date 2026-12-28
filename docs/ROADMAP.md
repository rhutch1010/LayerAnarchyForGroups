# LayerAnarchyGroups — Future Upgrades Roadmap

This document tracks planned and optional upgrades for **LayerAnarchyGroups** (WoW Forever).

## Implemented

- **Pre-Swap Safety Checks (`v0.2.3`)**: Before disbanding a group, automatically scans you (combat) and teammates (offline, in combat, dead/ghost ignoring Feign Death, on a flight path, or in another zone). Surfaces a 6-second amber double-press confirmation (`Swap anyway` + `Cancel`) in the minimalist widget and prints exact member details to chat. Configurable via **Pre-swap safety check** in the gear drawer and Blizzard Settings.

---

## Planned / Backlog Ideas

### 1. Scout Before Re-Inviting ("Check Layer First" Mode)
- **Problem:** When hunting rare spawns, world bosses, or low-competition farming spots, you may not want to pull your whole group into a layer before verifying the target is actually up.
- **Idea:** Add an optional **Hold re-invite (Scout mode)** toggle. After you land and settle on the new layer, the addon keeps your saved roster ready without auto-inviting. One click on **Bring group (N)** re-invites everyone, or one click on **Swap again** hops to another layer immediately while keeping the saved roster intact.

### 2. Coordinated Addon-to-Addon Group Sync
- **Problem:** Currently, 3+ member disbands rely on the leader clicking `UninviteUnit` (and teammates only see a chat message).
- **Idea:** Add a lightweight `LAG_SYNC` addon message channel over `PARTY` / `RAID` (`C_ChatInfo.SendAddonMessage`):
  - **Self-leave assist:** Teammates who also have `LayerAnarchyGroups` installed can automatically prompt or one-click leave cleanly when the leader starts a group swap (avoiding leader kick clicks or `UninviteUnit` restrictions).
  - **Auto-accept leader re-invite:** Teammates with the addon automatically accept the leader's re-invite once the leader lands on the new layer, eliminating missed/timed-out invites.
  - **Live status badge:** Teammates see `"Leader swapping layer..."` in their own widget while waiting.

### 3. Restore Full Raid & Party Setup
- **Problem:** Re-inviting a raid currently restores membership and converts back to raid, but does not recreate raid metadata.
- **Idea:** Snapshot and restore additional group state when re-inviting:
  - Raid assistants (`PromoteToAssistant`), main tank / main assist flags, and subgroup layout (`SetRaidSubgroup`).
  - Target raid markers (`SetRaidTarget`) if desired.
  - Loot method / threshold preferences where permitted by WoW Forever's API.

### 4. Expandable Saved-Roster Popover
- **Problem:** The minimalist widget intentionally shows a compact summary (`Saved 4: Bob, Alice, Dave +1`) to stay tiny.
- **Idea:** Clicking the saved-group notice opens a sleek Layer Anarchy-styled drawer (matching the Layers/Options drawers) listing every saved member with live per-person status badges (`Joined`, `Invited`, `Offline`, `In group`, `Declined`), a per-person **Re-invite** click, and a **Remove** button for someone who logged off.

### 5. In-Game Addon Icon & Gear-Drawer Settle Slider
- **In-game `IconTexture`:** Convert `docs/assets/curseforge-logo.png` into a power-of-two `.tga` (e.g., `Media/icon.tga` 64×64) and reference it via `## IconTexture:` in `LayerAnarchyGroups.toc` so the custom artwork appears in WoW Forever's AddOns list and Addon Compartment.
- **Gear-drawer settle slider:** Mirror the **Re-invite settle delay (1–15s)** slider from Blizzard Settings directly inside the widget's gear Options drawer alongside Scale and Opacity for quick tuning on the fly.
