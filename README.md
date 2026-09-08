# AC Race Lights

Context-aware race-light automation for Assetto Corsa using Custom Shaders Patch.

AC Race Lights is a client-side race assistant for safety and traffic communication. It controls only compatible vehicle hazards and momentary headlight-flash input. It never drives the car, changes physics, automates yielding, modifies race rules, or reveals information unavailable through normal player telemetry.

> **Release status — v0.1.1 stable:** this patch release includes the pit-lane lapping fix and has passed the automated validation suite, CSP runtime loading validation, and real-race validation by the maintainer. The app is ready to distribute to Assetto Corsa league drivers. See [Known Limitations](#known-limitations) for behavior that still depends on CSP, the car, or the server.

## What it does

- **Yellow Hazards** in Practice, Qualifying, and Race, with immediate activation and a 0.5-second clear delay.
- **Incident Warning** for a spin, strong reversed orientation, or a stopped car, using hazards plus a repeating triple flash.
- **Slow Vehicle Hazards** below 25 km/h after a predictable 3-second delay.
- **Automatic Lapping Flash** in Race only, requiring a real completed-lap difference and a physically ahead target within 0.8 seconds.
- **Manual driver priority:** detectable flash, hazard, or indicator input pauses automation for 10 seconds. Normal headlight ON/OFF is ignored.
- **Explicit hazard ownership:** the app never toggles hazards and never clears a state it did not activate.
- **Safe degradation:** modules disable themselves when a car does not expose the required lighting capability.
- Persistent settings, bounded advanced controls, optional transition notifications, and an opt-in debug panel.

The fixed priority is:

| Priority | State | Output |
| ---: | --- | --- |
| 1 | Manual Override | All automatic output released/suppressed |
| 2 | Incident | Hazards + repeating incident flash, where supported |
| 3 | Yellow | Hazards |
| 4 | Slow Vehicle | Hazards |
| 5 | Lapping | Per-target lapping flash |

## Requirements

- Assetto Corsa, original PC release.
- Custom Shaders Patch with Lua apps, `ac.StateCar` telemetry, turning-light APIs, and `ac.overrideCarControls()`.
- Content Manager is recommended for installation.

Runtime loading has been validated on CSP 0.2.11. An exact minimum CSP build has not been established; if the app does not load, update CSP first and include the CSP version and Lua log when reporting the problem.

## Installation

### Content Manager

1. Download `ACRaceLights-v0.1.1.zip` from the release package.
2. Drag the ZIP onto Content Manager.
3. Accept the install prompt.
4. Start a supported session and open **AC Race Lights** from the in-game app sidebar to review the settings.

### Manual installation

Extract the ZIP into the Assetto Corsa root. The archive already starts with `apps/`; do not extract it into an additional `apps` directory. These paths must exist:

```text
<Assetto Corsa>/apps/lua/ACRaceLights/ACRaceLights.lua
<Assetto Corsa>/apps/lua/ACRaceLights/manifest.ini
<Assetto Corsa>/apps/lua/ACRaceLights/src/...
```

To uninstall, remove only `<Assetto Corsa>/apps/lua/ACRaceLights/`. The app does not modify car, track, physics, or server files.

## Quick start for drivers

1. Enable Lua apps in CSP and install the package once.
2. Open **AC Race Lights** in-game and leave the master switch and desired modules enabled. All modules are enabled by default.
3. Keep **Notifications** and **Debug telemetry** off during normal racing unless you need them for verification.
4. Drive normally. The app starts monitoring automatically and respects manual lighting input.
5. If you press flash, hazards, or an indicator, automation pauses for 10 seconds. This lets the driver take control immediately.

The app is an assistant, not a replacement for league rules, spotters, marshals, or driver awareness. Drivers should continue to follow the league's communication and incident procedures.

## Configuration

All modules and the master switch default to ON. Notifications and debug telemetry default to OFF.

| Setting | Default | Range |
| --- | ---: | ---: |
| Yellow release delay | 0.5 s | 0–3 s |
| Spin threshold | 60 degrees | 30–100 degrees |
| Spin debounce | 0.25 s | 0.05–2 s |
| Strong reversed threshold | 120 degrees | 100–179 degrees |
| Stopped speed | 5 km/h | 0.5–15 km/h |
| Stopped delay | 1.0 s | 0.25–10 s |
| Incident recovery speed | 40 km/h | 10–100 km/h |
| Incident recovery delay | 2.0 s | 0.25–10 s |
| Incident flash interval | 3.0 s | 1–10 s |
| Slow speed threshold | 25 km/h | 10–50 km/h |
| Slow activation delay | 3.0 s | 0.5–15 s |
| Slow recovery speed | 40 km/h | 20–100 km/h |
| Slow recovery delay | 2.0 s | 0.25–10 s |
| Lapping trigger gap | 0.8 s | 0.2–3 s |
| Lapping repeat interval | 5.0 s | 2–20 s |
| Manual override | 10.0 s | 3–30 s |

Unsafe relationships are corrected automatically: the reversed angle remains above the spin threshold, and recovery speed remains above its activation threshold.

## Automatic behavior

### Yellow Hazards

When CSP presents `ac.FlagType.Caution` to the local player, hazards are requested immediately. Once caution clears, it must remain clear for the configured release delay before an app-owned hazard state is released. A returning yellow cancels the release timer.

Yellow works in Practice, Qualifying, and Race. It is suppressed in the player's pit lane, before active driving, during replay/pause/results/loading, and under Manual Override or Incident.

### Incident Warning

Incident is activated outside the pit lane by any of these conditions:

- orientation error above 60 degrees for at least 0.25 seconds;
- orientation error above 120 degrees immediately; or
- speed below 5 km/h for 1 second.

Off-track state and reverse gear are not triggers. Track direction comes from points sampled before and after the car on the AI spline; the angle is compared with the car's body `look` vector.

Incident requests hazards and repeats this non-blocking sequence every 3 seconds:

```text
FLASH 150 ms / 100 ms pause / FLASH 150 ms / 100 ms pause / FLASH 150 ms
```

Normal recovery requires alignment and speed above 40 km/h for 2 continuous seconds. A slow rejoin can hand ownership directly to Slow Vehicle without an intermediate hazard OFF command.

### Slow Vehicle

Slow Vehicle requests hazards after speed remains below 25 km/h for 3 seconds outside the pit lane. It does not diagnose damage, tyres, sector pace, or nearby cars. It clears after speed remains above 40 km/h for 2 continuous seconds.

Incident, Yellow, and Slow all request the same hazard level through one arbiter. Transitions such as Incident to Slow or Yellow to Slow do not send an intermediate OFF command.

### Automatic Lapping Flash

Lapping operates only in Race. A target must:

- have completed at least one fewer lap than the player;
- be physically ahead using wrap-safe circular spline distance;
- not be side-by-side with the player; and
- be within the configured relative gap.

Class difference and race position are irrelevant. A faster-class car, same-lap car, physically trailing car, or car approaching from behind to unlap itself is not a target. Opponents currently in the pit lane or pit box are excluded.

Only the closest qualifying car ahead is selected. Timing uses bounded crossing history from `lapCount + splinePosition`, with a short progress-rate fallback while history warms up. Side-by-side suppression combines longitudinal world separation, car dimensions, and total world distance.

The per-target sequence is:

```text
FLASH 150 ms / 250 ms pause / FLASH 120 ms / 100 ms pause / FLASH 120 ms
```

It may repeat every 5 seconds while the same target remains valid. Overtake completion is immediate when the target moves from physically ahead to behind. A newly eligible next target can receive its first sequence immediately.

## Manual Override

Detectable manual flash, hazards, left indicator, or right indicator starts the configured Manual Override, which defaults to 10 seconds. The scheduler cancels, app-owned hazards are released, and no automatic module can write output during that period. Conditions continue to be reevaluated where safe, so a yellow or other valid state can resume immediately when the timer expires without needing a new state edge.

Normal persistent headlight ON/OFF changes do not start Manual Override because automatic headlights are outside this project's scope.

The app observes standard CSP bindings (`ACTION_HEADLIGHTS_FLASH`, `__EXT_HAZARDS`, `__EXT_TURNSIGNAL_LEFT`, and `__EXT_TURNSIGNAL_RIGHT`) plus unexpected readable signal-state changes. CSP does not publish a universal input-origin event for every private mod-car control; see [Known Limitations](#known-limitations).

## Car compatibility

Not all Assetto Corsa cars expose the same lighting capabilities.

| Capability | Detection/control | Degradation |
| --- | --- | --- |
| Hazards | Read `car.hazardLights`; explicitly set `ac.TurningLights.Hazards` or `None`; verify ON | Yellow and Slow disable; Incident can continue with flash only |
| Headlight flash | Require `car.hasFlashingLights`; write momentary `overrideCarControls().headlightsFlash` | Lapping disables; Incident continues with hazards only |
| Indicators/manual state | Read standardized turning-light fields and bindings | Unknown private controls may not be detectable |
| Track orientation | Sample AI spline with `trackProgressToWorldCoordinateTo()` | Spin/reversed detection disables; stopped detection remains |

`hasTurningLights` is advisory because some car configurations report it incorrectly. AC Race Lights makes one explicit, state-verified hazard request; if the actual state does not change within 0.5 seconds, hazard output becomes unsupported for that car/session. It never falls back to a blind toggle.

## Online behavior

The app is local and contains no networking. Each driver who wants the assistant must install it locally. It reads telemetry CSP already provides to that player and writes only local player-car lighting controls. It does not send custom packets, alter server rules, inspect hidden race-control data, or control another car.

The app has been exercised successfully in real races. Whether other clients see a given car's hazards or flash state still depends on CSP, the server, and the car configuration. League administrators should test visibility on their target server before treating the lights as a guaranteed remote communication channel.

## Known limitations

- The exact minimum compatible CSP build is not established; runtime loading is validated on CSP 0.2.11.
- `raceFlagType` is the one caution CSP currently presents to this client, not a complete concurrent sector-flag model.
- Private car-script signal controls without standardized bindings or readable state cannot always be identified as manual input.
- A manual flash pressed in the exact same frame as an app-generated flash might be indistinguishable through observable state; standardized binding observation reduces but cannot eliminate that CSP limitation.
- AI-spline anomalies can make orientation unavailable or inaccurate at a specific track location; the app degrades orientation detection rather than guessing.
- Relative-gap history needs a brief warm-up and uses player progress rate as a bounded fallback.
- Side-by-side geometry is conservative and requires validation across unusually sized mod vehicles.
- Remote replication and replay visibility are controlled by CSP, the server, and the car; the app does not guarantee them.

## Troubleshooting

- **App is absent from the sidebar:** verify the exact `apps/lua/ACRaceLights/manifest.ini` path and enable Lua apps in CSP.
- **Nothing happens before green:** this is intentional; the pre-race/grid guard waits for authoritative active-driving state.
- **Nothing happens in the pits:** all automation is intentionally disabled for the player in pit lane or a pit box.
- **Yellow is shown but hazards do not change:** inspect Debug for hazard capability/ownership and the CSP Lua log for `[ACRaceLights]` warnings.
- **Lapping never flashes:** it requires Race, a completed-lap deficit for the target, physical ahead position, the configured gap, no side-by-side overlap, and flash capability.
- **Hazards remain on after automation:** the app clears only `AUTO` ownership. A `MANUAL` state must be cleared with the driver's normal control.
- **Incident spin detection is unavailable:** the track must expose usable AI-spline world coordinates.

When reporting a problem, include the CSP version, car, track, session type, whether the session was online, a description of the expected behavior, and relevant Lua-log lines. The optional Debug panel can provide additional telemetry.

## For league administrators

Distribute the single file `ACRaceLights-v0.1.1.zip` to drivers. It is a client-only Content Manager package: no server installation, car modification, track modification, or league-side plugin is required.

Recommended rollout:

1. Ask drivers to install the ZIP through Content Manager before an official event.
2. Keep the default settings for the first event; advanced values are bounded in-app.
3. Explain that manual lighting input always has priority for 10 seconds.
4. Clarify that the app supplements, and does not replace, the league's yellow-flag, incident, blue-flag, and marshal procedures.
5. If visible communication to other drivers matters, verify hazard/flash replication on the league's exact CSP, server, and car combination.

## Development and validation

```powershell
npm ci
npm run validate
powershell -NoProfile -File scripts/package.ps1
```

Runtime source is under `apps/lua/ACRaceLights/`. Pure logic has no CSP globals; `ACRaceLights.lua` is the telemetry/UI/output adapter. See [Architecture](docs/ARCHITECTURE.md), [CSP API research](docs/CSP_API_RESEARCH.md), and [Testing](TESTING.md).

`npm run validate` parses every shipped/test Lua file with Lua 5.2 grammar, runs the deterministic pure-Lua suite through the MIT-licensed Fengari test-only CLI, and executes a mocked CSP lifecycle smoke test. The current suite covers 25 named pure scenarios plus the end-to-end mock. The package script validates the Content Manager archive shape.

## Contributing

Issues and pull requests are welcome. Keep changes client-side and CSP-native, preserve manual priority and explicit ownership, add deterministic coverage for logic changes, update the in-game matrix when relevant, and use Conventional Commits.

## License

[MIT](LICENSE). Development-only validator dependencies and their licenses are listed in [Third-party notices](THIRD_PARTY_NOTICES.md); no third-party runtime library is shipped in the Content Manager ZIP.
