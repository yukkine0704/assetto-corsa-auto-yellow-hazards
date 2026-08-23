# Auto Yellow Hazards for Assetto Corsa

Auto Yellow Hazards is a small, client-side [Custom Shaders Patch (CSP)](https://github.com/ac-custom-shaders-patch/acc-lua-sdk) Lua app for Assetto Corsa. When CSP presents a yellow/caution flag to the local player, it explicitly enables compatible hazard lights once; once that flag clears, it explicitly disables only the hazard state the app owns. It never changes physics, AI, server rules, or flag behavior.

## Screenshots

_Screenshot placeholder — the app is intentionally a background quality-of-life feature with a compact settings window._

## Features

- Uses the CSP-native `raceFlagType`/`ac.FlagType.Caution` state, not screen parsing or simulated input.
- Uses explicit `ac.setTurningLights(ac.TurningLights.Hazards|None)` calls, never a toggle command.
- Debounces yellow activation (0.25 s) and release (0.10 s) by default.
- Preserves hazards that were already manually enabled before a yellow flag.
- Relinquishes ownership if the driver changes the indicator state while the app is active.
- Supports configurable Race, Qualifying, and Practice sessions.
- Detects pre-green formation movement in Race sessions and keeps hazards active through a rolling start.
- Skips pit areas by default and releases its own state on pit entry, reset/teleport, session end, menu/loading, disabled sessions, and replay mode when CSP exposes it.
- Safely skips cars without CSP turning-light support.
- Keeps all user-facing notifications off by default while automation and internal logging continue in the background.

## Requirements

- Assetto Corsa (original PC release).
- Custom Shaders Patch with Lua apps and turning-light APIs. CSP 0.2.0 or newer is recommended; earlier builds are not supported or tested by this project.
- Content Manager is recommended for drag-and-drop installation, but not required.

## Installation

1. Download `AutoYellowHazards-v0.2.0.zip` from the release assets.
2. Drag the ZIP onto Content Manager and accept the installation. The archive has the verified CSP app path `apps/lua/AutoYellowHazards/`.
3. Alternatively, extract the ZIP into your Assetto Corsa root so these files exist:

   ```text
   <Assetto Corsa>/apps/lua/AutoYellowHazards/AutoYellowHazards.lua
   <Assetto Corsa>/apps/lua/AutoYellowHazards/manifest.ini
   ```

4. Start a supported session. Open **Auto Yellow Hazards** from the in-game app sidebar to change settings. The monitor remains active while that small window is closed.

## Configuration

| Setting | Default | Meaning |
| --- | --- | --- |
| Enable automatic hazards | On | Master switch for all automation |
| Race / Qualifying / Practice | On | Sessions in which automation may run |
| Activate in pit lane | Off | Keep automation active in a pit box or pit lane |
| Yellow activation delay | 0.25 s | Stable yellow time required before enabling |
| Yellow release delay | 0.10 s | Stable clear time required before releasing |
| Show notifications | Off | Opt in to minimal, transition-only toasts and status text; automation and internal logs continue when off |
| Automatic hazards during rolling starts | On | Arms when pre-green formation movement reaches the configured threshold; releases at green/race start |
| Formation movement threshold | 5 km/h | Minimum pre-green speed that identifies rolling formation movement |
| Simulate yellow flag locally | Off | Tests this app’s logic only; does not create a CSP/server flag or alter physics |

## CSP API and flag semantics

The implementation was checked against the official [CSP Lua SDK](https://github.com/ac-custom-shaders-patch/acc-lua-sdk), [CSP internal app examples](https://github.com/ac-custom-shaders-patch/acc-lua-internal), and [default CSP Lua apps](https://github.com/ac-custom-shaders-patch/app-csp-defaults).

- Flag detection is `ac.getSim().raceFlagType == ac.FlagType.Caution`.
- CSP exposes this as one currently presented flag enum, not a collection of sector/global flags. The API does not identify its geographic scope or expose concurrent flags. Therefore the app reacts only when CSP itself reports **Caution** to this client; it does not derive competitive information from other cars, sectors, or server data.
- Compatibility/state checks are `ac.getCar(0).hasTurningLights` and `ac.getCar(0).hazardLights`.
- Control is `ac.setTurningLights(ac.TurningLights.Hazards)` and `ac.setTurningLights(ac.TurningLights.None)`.

### Rolling-start behavior

CSP does not expose one universal “formation lap” phase for every server, mod, and race mode. Auto Yellow Hazards therefore uses a conservative local detector: in a Race session, before `isSessionStarted` and before `ac.FlagType.Start` (green), it arms once the player exceeds the configurable formation-movement threshold. Once armed, hazards remain requested even if the formation briefly slows or stops, and are released at the first green/start indication. A normal standing start should not arm because the first meaningful movement occurs after green.

Disable **Automatic hazards during rolling starts** for race formats where this heuristic does not match the organizer’s procedure.

## Compatibility and manual controls

Cars need CSP turning lights configured to participate. `hasTurningLights` is treated as advisory metadata rather than a hard veto because some car configurations can accept the explicit CSP hazard command while reporting that field incorrectly. The app first preserves an already-active manual `hazardLights` state, then verifies whether its explicit command changes observable hazard state. If it does not, it logs one warning, optionally shows a small unavailable notice, and otherwise continues safely.

User-facing notifications are disabled by default. With **Show notifications** off, the app does not emit toasts or render its live status block; automatic hazard control and CSP Lua logging continue normally. When enabled, notifications are emitted only for state transitions, such as `AUTO HAZARDS / YELLOW FLAG` and `AUTO HAZARDS / CLEAR`, rather than once per update frame.

The app reads the actual `hazardLights` state before enabling anything. If hazards were already on, it leaves them on and never clears them. If the app enabled hazards and the player subsequently changes the indicator state, it gives up ownership and will not reverse that later. CSP does not expose the origin of every input event, so it cannot distinguish every possible simultaneous manual action; the ownership approach is the most reliable behavior available from the documented state and explicit setter APIs.

## Local test switch

For a repeatable offline test, open the app and enable **Simulate yellow flag locally**. After the configured activation delay, the app follows its normal automatic-hazard path. Disable it to test release. This setting overrides only the app’s input boolean: it does not call `physics.overrideRacingFlag()`, does not show or alter CSP’s actual race flag, and does not affect physics, AI, server state, or other clients.

## Multiplayer, replay, and privacy

The app is entirely client-side. It performs no networking and does not modify server behavior. CSP documentation examined for this release does not guarantee that `setTurningLights()` is synchronized to other clients, so multiplayer visibility is **not confirmed**. Test local and remote visibility on each target server before relying on it.

When the optional CSP replay state is available, the app disables itself in replay mode. It does not insert new hazard changes into an existing replay. Whether a live-session light change is recorded or visible in replay depends on CSP/car behavior and remains an explicit validation item in [TESTING.md](TESTING.md).

## Troubleshooting

- **No hazard lights:** confirm CSP is enabled, the app is in `apps/lua/AutoYellowHazards`, and the car has CSP turning lights. Open the app window for its current status and inspect CSP Lua logs for `[AutoYellowHazards]`.
- **Nothing happens under a yellow:** ensure the current session type is enabled and the car is not in the pit area (unless enabled in settings). The flag must remain stable for the configured activation delay.
- **Hazards stay on:** the app only clears hazards it turned on. If it reports a manual/unowned state, clear hazards with the car's normal binding.
- **Online behavior differs:** server policy and other clients' CSP installations can affect visual replication. The feature is designed to remain local and harmless when replication is unavailable.

## Uninstall

Delete `<Assetto Corsa>/apps/lua/AutoYellowHazards/`. No car, track, physics, or server files are modified. CSP may retain the app's saved preference values independently; leaving them has no effect once the app files are removed.

## Development

```powershell
git clone https://github.com/yukkine0704/assetto-corsa-auto-yellow-hazards.git
cd assetto-corsa-auto-yellow-hazards
npm ci
npm run check:lua
powershell -NoProfile -File scripts/package.ps1
```

The source app lives in `apps/lua/AutoYellowHazards/`. The packaging script produces an installable ZIP containing only the `apps/` tree. Run the complete in-game matrix in [TESTING.md](TESTING.md) before declaring a build production-ready.

## Contributing

Issues and pull requests are welcome. Please keep changes CSP-native, avoid physics/server behavior, include an updated manual test result where relevant, and use Conventional Commit messages.

## License

[MIT](LICENSE).

> Initial implementation in progress. See the release documentation for installation and compatibility details.
