# Layer Anarchy Groups (WoW Forever)

Standalone, self-hosted **World of Warcraft: Forever** (`Interface: 16001`) GPL-3.0 fork of **Layer Anarchy** (originally by `srhinos`), upgraded with full **group-aware layer swapping**.

### Features
- **All 4 live WoW Forever layer networks:** Connects to **LayerSwap** (including *Bulo Layer Forever* and *Forever Simple Layer*), **VoidNet**, **Forever Layer Hop**, and **AutoLayer**—finding real live hosts on WoW Forever immediately.
- **Exact minimalist HUD & widget:** Keeps Layer Anarchy's exact dark flat widget, gear Options drawer, Network stats drawer, Layers list, minimap button, `/1`-safe 10-second delayed channel management, and Forever `SmartNavigation` / ConsolePort controller support.
- **Group Swap (`GroupSwap.lua`):** Clicking **Swap** (or a specific Layer) while in a party or raid:
  1. Saves all other group members (`party1`–`party4` or `raid1`–`raid40`) into `LayerAnarchyGroupsDB` (persists across `/reload` for 15 minutes).
  2. Optionally announces in `/p` or `/ra` before disbanding.
  3. Disbands cleanly (auto-disbands 2-person parties via `LeaveParty`, or lets the leader step through `UninviteUnit` clicks with a `Kick (N)` button if Forever limits kicks per click; warns cleanly if you are not leader).
  4. Runs Layer Anarchy's full multi-network swap engine to move you onto a new layer and leave the host group.
  5. Automatically invites everyone back with staggered `InviteUnit` calls, live rejoin tracking, a one-click **Re-invite (N)** retry button, and **To Raid (N)** conversion for >5-player raids.
- **Native Blizzard Settings & Addon Compartment:** Also discoverable under **Options → AddOns → Layer Anarchy Groups** and Forever's Minimap Addon Compartment.

---

## Deploying Locally

Double-click **[deploy.bat](deploy.bat)** (auto-detects `D:\World of Warcraft\_forever_\Interface\AddOns` and other common install paths), then:

1. In WoW Forever's **Character Select → AddOns**, **disable the original `LayerAnarchy`** (or click the built-in **"Disable & reload"** button if both are loaded) and enable **Layer Anarchy Groups**.
2. Log in (or `/reload` after updates).
3. If `/1` General was previously displaced, run `/lag fixchat` once.

---

## Slash Commands

| Command | Action |
|---|---|
| `/lag` | Toggle window visibility |
| `/lag swap` | Start a solo/group swap or advance the current kick/re-invite step |
| `/lag reinvite` | Re-invite remaining saved group members |
| `/lag cancel` | Cancel an active swap or disband (keeps saved roster) |
| `/lag clear` | Clear the saved group roster |
| `/lag host on` / `/lag host off` | Toggle hosting for other players |
| `/lag options` | Open Blizzard Settings → AddOns → Layer Anarchy Groups |
| `/lag focus` | Acquire/release Forever controller focus |
| `/lag fixchat` | Leave old test channels and restore `/1` General |
| `/lag diag` | Open the copyable diagnostic report |

---

## Self-Hosting Releases

- Build a clean ZIP locally:
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\scripts\package.ps1 -Version 0.2.0
  ```
- Or push a git tag (`git tag v0.2.0 && git push origin v0.2.0`) to let `.github/workflows/release.yml` automatically build and attach `LayerAnarchyGroups-0.2.0.zip` to a GitHub Release.

## License

GNU General Public License v3.0 ([LICENSE](LICENSE)), derived from [Layer Anarchy](https://github.com/srhinos/LayerAnarchy) by `srhinos`.
