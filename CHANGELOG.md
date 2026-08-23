# Changelog

All notable changes to this project are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Changed

- User-facing notifications are now opt-in and disabled by default; disabling them also hides the live status block without affecting automatic hazard behavior or internal logging.
- Enabled hazard notifications use minimal state-transition messages and suppress duplicate notices while the state is unchanged.

## [0.2.0] - 2026-08-19

### Added

- Rolling-start hazard mode for Race sessions: arms after pre-green formation movement and releases at green/race start.
- Configurable formation movement threshold, defaulting to 5 km/h.

## [0.1.2] - 2026-08-19

### Fixed

- Preserve manually enabled hazards before checking advisory car-compatibility metadata.
- Attempt and verify explicit CSP hazard control even when a car reports `hasTurningLights = false`, avoiding false unavailable warnings for compatible car configurations.

## [0.1.1] - 2026-08-18

### Added

- A clearly labelled local yellow simulation switch for testing the app’s debounce and hazard-control state machine without changing CSP race state, physics, AI, or online servers.

## [0.1.0] - 2026-08-18

### Added

- CSP Lua app that observes `raceFlagType` and responds to `ac.FlagType.Caution` transitions.
- Explicit CSP hazard control using `ac.setTurningLights()`; no simulated keyboard input.
- Ownership-aware handling that preserves hazards already enabled manually.
- Configurable session scope, pit-lane behavior, delays, and notifications.
- Safe exits for pits, car reset/teleport, session end, loading/menu, disabled sessions, and replay mode when exposed by CSP.
- Content Manager-compatible package layout and Lua syntax validation.
