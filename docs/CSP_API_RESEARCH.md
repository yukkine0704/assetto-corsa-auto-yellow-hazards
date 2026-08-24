# CSP API research

Research was refreshed on 2026-08-23 against temporary clones of these first-party repositories and commits:

- [`ac-custom-shaders-patch/acc-lua-sdk`](https://github.com/ac-custom-shaders-patch/acc-lua-sdk) at `7cf60f5a406820ee4e39f3a62ed121fa36274001`
- [`ac-custom-shaders-patch/acc-lua-internal`](https://github.com/ac-custom-shaders-patch/acc-lua-internal) at `2031bd2d7c913e0aad3ff18a3bab86ffccad1326`
- [`ac-custom-shaders-patch/app-csp-defaults`](https://github.com/ac-custom-shaders-patch/app-csp-defaults) at `8eac3e9d9dd8fb30da6871c3638ea01cb63f0caa`

The public repositories were the implementation basis. A later Steam-library audit found the local installation in a nonstandard library at `D:\Games\steam dota\steamapps\common\assettocorsa`. Its bundled `extension\internal\lua-sdk\ac_apps` documentation independently confirmed the APIs below for CSP 0.2.11 b3465. On 2026-08-24 that runtime compiled every shipped module and loaded AC Race Lights successfully in an offline Practice smoke test.

## Session and flag state

AC Race Lights reads the cached simulation structure from `ac.getSim()` and the current session from `ac.getSession(sim.currentSessionIndex)`.

The relevant simulation fields are:

- `raceFlagType`, compared with `ac.FlagType.Caution` for the caution currently presented to this client;
- `isSessionStarted`, `isSessionFinished`, `isPaused`, `isInMainMenu`, `isReplayActive`, and `isLookingAtSessionResults` for conservative lifecycle guards;
- `carsCount` and `trackLengthM`; and
- `currentSessionIndex`.

The session `type` is compared with `ac.SessionType.Practice`, `ac.SessionType.Qualify`, and `ac.SessionType.Race`. Lapping automation is enabled only for Race.

`raceFlagType` is one enum, not an API for every sector flag at once. The app acts only on the caution CSP presents to the local player and does not infer hidden race-control information.

## Player and opponent telemetry

`ac.getCar(0)` is the player. `ac.iterateCars()` is the full-grid iterator; the camera-distance and leaderboard variants are deliberately not used for physical target selection.

The app reads these `ac.StateCar` values when available:

- dynamic identity/state: `index`, `isActive`, `isConnected`, `isAIControlled`, `justJumped`;
- race progress: `lapCount`, `splinePosition`, `racePosition` (debug only);
- motion/pose: `speedKmh`, `position`, `look`, `side`, `aabbSize`;
- pit state: `isInPit`, `isInPitlane`;
- lighting capability/state: `hasTurningLights`, `hazardLights`, `turningLeftOnly`, `turningRightOnly`, `turningLeftLights`, `turningRightLights`, `hasFlashingLights`, `flashingLightsActive`, `headlightsActive`, `lowBeams`; and
- cached metadata accessors: `car:id()`, `car:driverName()`, and `car:driverNumber()`.

Static metadata is cached by car index and ID. Dynamic progress is sampled at 10 Hz into bounded ring buffers.

## Track direction and progress

Race progress is `lapCount + splinePosition`. Physical ahead/behind uses the shortest signed circular spline delta, so `0.99 -> 0.01` is ahead and an opponent approaching from behind to unlap itself is not selected.

For incident orientation, the app samples the AI spline immediately before and after the player's `splinePosition` with `ac.trackProgressToWorldCoordinateTo(progress, destination)`. The flattened direction between those points is compared with the flattened `car.look` vector. If spline sampling is unavailable or invalid, orientation-based Incident detection degrades off while stopped-car detection remains available.

The timing-history design is compatible with the separate local Multiclass Relative project, but no code or runtime dependency is imported from that app. AC Race Lights ships standalone.

## Turning lights and `__EXT_HAZARDS`

The SDK enum is explicit:

```lua
ac.TurningLights.None    -- 0
ac.TurningLights.Left    -- 1
ac.TurningLights.Right   -- 2
ac.TurningLights.Hazards -- 3
```

The physical command is `ac.setTurningLights(...)`. The default CSP Unbound app demonstrates reading `car.hazardLights`, `car.turningLeftOnly`, and `car.turningRightOnly` before issuing this explicit setter. It also identifies the user bindings `__EXT_HAZARDS`, `__EXT_TURNSIGNAL_LEFT`, and `__EXT_TURNSIGNAL_RIGHT`.

AC Race Lights never uses a hazard toggle. It observes actual state before a setter call, verifies an ON request, and sends `None` only while it still owns the automatic hazard state. A pre-existing hazard state is classified as manual/unknown and is never claimed or cleared.

`hasTurningLights` is advisory: older/modded car configurations can report it inaccurately. The controller safely probes one explicit ON request and verifies `hazardLights`. Failure disables hazard output for that car/session.

## Headlight flash

The official default Unbound app checks `car.hasFlashingLights`, displays `car.flashingLightsActive`, and generates the momentary input by setting `ac.overrideCarControls().headlightsFlash = true`. The SDK documents `headlightsFlash` as a one-frame value which CSP resets.

AC Race Lights uses the same momentary control only during scheduler ON phases. It never calls `ac.setHeadlights()` and never changes persistent normal-headlight state. If `hasFlashingLights` is false or the override structure cannot be acquired, flash output is disabled while hazard-only behavior remains available.

## Manual input visibility

The standardized CSP bindings are observed with `ac.ControlButton` where available, with state-transition fallbacks from the car lighting fields. `ACTION_HEADLIGHTS_FLASH` is treated as manual flash input. Persistent normal headlight ON/OFF changes are intentionally ignored.

CSP does not expose a universal origin tag for every car-specific extended-light change. A mod car can define private controls which cannot be distinguished from other state changes. The app therefore documents this limit and relinquishes ownership whenever an unexpected standardized signal-state change is observable.

## Packaging

The verified Lua-app package shape used by the official default apps and the predecessor project is:

```text
apps/
  lua/
    ACRaceLights/
      ACRaceLights.lua
      manifest.ini
      src/...
```

The manifest uses `LAZY = NONE` so `script.update(dt)` continues while the settings window is closed. The generated ZIP contains only this runtime `apps/` tree.
