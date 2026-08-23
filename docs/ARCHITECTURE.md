# Architecture

AC Race Lights separates four concerns:

1. **Telemetry adapter** converts CSP structures into a small snapshot and applies session, replay, grid, reset, and pit guards.
2. **Detectors** update Yellow, Incident, Slow Vehicle, and Lapping conditions without touching vehicle lights.
3. **Arbiter** resolves one immutable output request using `MANUAL > INCIDENT > YELLOW > SLOW > LAPPING`.
4. **Light controller** owns physical hazard output and drives a non-blocking flash scheduler.

Runtime dependencies point inward toward pure Lua modules. Only `ACRaceLights.lua` knows about CSP globals such as `ac`, `ui`, and `vec3`, which allows the state machine and scheduler to execute in deterministic tests outside Assetto Corsa.

## Requests and transitions

The arbiter receives a context with guard/manual state plus detector booleans. Its output is one of:

| State | Hazards | Sequence |
| --- | --- | --- |
| OFF / GUARDED / MANUAL | no request | none |
| INCIDENT | requested when supported | incident triple flash when supported |
| YELLOW | requested | none |
| SLOW | requested | none |
| LAPPING | no request | lapping `1 + 2` flash |

Hazards are a level request, not an event. Moving between Incident, Yellow, and Slow therefore keeps one continuous request and cannot produce an OFF/ON toggle between states.

Flash sequences are canceled as soon as the selected sequence name or lapping target changes. Incident sequences restart every configured 3 seconds while Incident remains selected. Lapping sequences are rate-limited per target and a newly selected target is immediately eligible.

## Ownership

Hazards use `NONE`, `PENDING`, `AUTO`, `MANUAL`, `UNKNOWN`, or `UNSUPPORTED` ownership states.

- Already ON before an automatic request: `MANUAL`/unowned.
- Explicit ON accepted but not yet observed: `PENDING`.
- Explicit ON observed before verification timeout: `AUTO`.
- Explicit ON never observed: `UNSUPPORTED` for the rest of the car/session.
- Unexpected driver signal input or signal-state change: automatic ownership is abandoned and the manual-override timer starts.

An OFF command is permitted only from `AUTO` or a still-relevant `PENDING` request. The controller never clears manual, unknown, or unsupported state.

## Contradictory recovery requirements

The requested behavior contains both a strict Incident recovery rule (aligned and above 40 km/h for 2 seconds) and an explicit Incident-to-Slow example at 18 km/h. The state machine implements the narrow safety-preserving exception needed by that example: once the car is aligned, is no longer stopped (at or above the stopped threshold), and Slow Vehicle is already established, Incident hands visible control directly to Slow. Hazards stay continuously requested and incident flashes stop. In all other cases the strict 40 km/h / 2 second recovery rule applies.

## Performance bounds

- Full-grid dynamic telemetry is sampled at 10 Hz.
- Timing histories use fixed-capacity ring buffers (128 samples per active car).
- Static car metadata is cached and refreshed only when a car ID changes.
- Detector and scheduler state tables are fixed-size; stale per-target repeat entries are pruned.
- No blocking wait, sleep, file scan, network request, or unbounded table runs in `script.update(dt)`.

