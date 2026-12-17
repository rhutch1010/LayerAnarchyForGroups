# LayerAnarchyGroups — Implementation Matrix & Checkpoint

## Target & Revision Snapshot
- **Target:** WoW Forever (`forever` / `camelot`), bundled source pin `1.60.1.71139` (`d9c22e32cb240afb82bb2ecefbb78ef935333f59`), derived `## Interface: 16001`.
- **UI Mock-up Choice:** `Implement directly`
- **Forever Testing Route Choice:** Direct manual testing in live WoW Forever client (user selected).

## Slice Matrix

| Req ID | Slice / Module | Files | Impl Status | Static Checks | Simulator / In-Game |
|---|---|---|---|---|---|
| `REQ-001` | TOC, Namespace, SavedVars & Migrations | `LayerAnarchyGroups.toc`, `Core.lua` | Implemented | Passed (TOC existence, block/delimiter balance, `@project-version@` stamp in ZIP) | Not run |
| `REQ-009` | Localization Catalog & Locale Overrides | `Locales/Base.lua`, `Locales/deDE.lua`, `Locales/esES.lua` | Implemented | Passed (146 base keys, 0 missing `L.*` refs, 0 unknown keys, 0 placeholder mismatches) | Not run (native review pending for `deDE`/`esES`) |
| `REQ-005` | Safe Layer Fingerprint & History | `LayerTracker.lua` | Implemented | Passed (block/delimiter balance, secret-value guards present) | Not run |
| `REQ-002`, `REQ-003`, `REQ-006` | Roster Snapshot, Disband & Raid-Aware Re-Invite | `GroupManager.lua` | Implemented | Passed (block/delimiter balance) | Not run |
| `REQ-004` | P2P Addon Protocol, Channel & Universal Host | `Network.lua` | Implemented | Passed (block/delimiter balance) | Not run |
| `REQ-003`, `REQ-004`, `REQ-006` | End-to-End Group Swap State Machine | `StateMachine.lua` | Implemented | Passed (block/delimiter balance) | Not run |
| `REQ-008` | Native Settings Menu Integration | `Options.lua` | Implemented | Passed (block/delimiter balance) | Not run |
| `REQ-010` | Gamepad Focus, Hints & Diagnostics | `Controller.lua` | Implemented | Passed (block/delimiter balance) | Not run (physical hardware check pending) |
| `REQ-007` | Native Forever HUD Window, Slash Cmds, Compartment | `UI.lua`, `Bindings.xml` | Implemented | Passed (XML valid, 6/6 global entrypoints verified, block/delimiter balance) | Not run |
| `REQ-011` | Packaging, Deploy Script, CI & Docs | `.pkgmeta`, `.gitignore`, `scripts/package.ps1`, `.github/workflows/release.yml`, `README.md`, `CHANGELOG.md` | Implemented | Passed (ZIP built & inspected: 13 POSIX entries under `LayerAnarchyGroups/`, version `0.1.0` stamped) | N/A |

## Localization Coverage

| Locale | Status | Reviewer | Notes |
|---|---|---|---|
| `enUS` (Base) | Complete | Author | 146 keys + `__index` key fallback |
| `deDE` | Unreviewed | Automated draft | Natural WoW terminology draft; requires native German speaker review |
| `esES` | Unreviewed | Automated draft | Natural WoW terminology draft; requires native Spanish speaker review |

## Resume Checkpoint
- **Current State:** All implementation slices complete and packaged into `dist/LayerAnarchyGroups-0.1.0.zip`. Note: `luac` and `node` were not installed in this environment's PATH, so static checks used PowerShell XML/TOC/locale/delimiter verification rather than a Lua 5.1 bytecode compiler or `validate-addon.mjs`.
- **Remaining In-Game Validation (WoW Forever):**
  1. Confirm `select(4, GetBuildInfo()) == 16001` on live Forever client (`/lag diag`).
  2. Test 2-person party disband (`LeaveParty`) and 3+ party leader disband (`UninviteUnit` single-click vs multi-click behavior).
  3. Test host invite flow, layer-change detection vs settle timer, and `LeaveParty` after host join.
  4. Test automatic staggered re-invite vs one-click Re-invite button and Raid conversion (`ConvertToRaid`).
  5. Test Blizzard Settings discovery (`Options -> AddOns -> Layer Anarchy Groups`), `/reload`, and full client restart persistence.
  6. Test physical controller focus (`/lag focus`, D-Pad navigation, `PAD1`/`PAD2` release handling, atlas hints).
