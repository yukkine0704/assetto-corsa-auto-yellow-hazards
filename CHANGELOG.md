# Changelog

All notable changes to AC Race Lights are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.1.1] — 2026-09-08

Patch release for league distribution.

### Fixed

- Lapping target selection now ignores cars currently in the pit lane or pit box, including when the player crosses the start/finish line.

## [0.1.0] — 2026-08-28

First complete release of AC Race Lights for distribution to Assetto Corsa league drivers.

### Added

- Yellow Hazards, Incident Warning, Slow Vehicle Hazards, and Race-only Automatic Lapping Flash, all enabled by default.
- Central `MANUAL > INCIDENT > YELLOW > SLOW > LAPPING` arbitration.
- Ten-second manual override with standardized CSP binding and observable-state detection; normal headlight ON/OFF is excluded.
- Explicit, verified hazard ownership with safe unsupported-car degradation and no blind toggles.
- Reusable non-blocking incident and lapping flash scheduler.
- AI-spline orientation measurement, stopped detection, recovery debounce, and Incident-to-Slow direct handoff.
- Wrap-safe physical target selection, bounded timing history, per-target repeat state, side-by-side suppression, and immediate overtake completion.
- Player pit, pre-race grid, replay, pause, results, loading, reset, finished-session, and AI-control guards.
- Persistent master/module settings, opt-in notifications, bounded Advanced controls, and opt-in Debug telemetry.
- Twenty-five deterministic logic scenarios, mocked CSP lifecycle smoke test, Lua syntax validation, CI, and validated ZIP generation.
- CSP API research, architecture, compatibility, installation, development, and explicit in-game test documentation.

### Validation

- CSP 0.2.11 runtime compile/load smoke validation with the Kunos Mazda MX-5 Cup at Magione.
- Real-race validation by the maintainer, with the app reported to operate correctly in actual races.

## Predecessor history

The repository contains Auto Yellow Hazards tags `v0.1.0` through `v0.2.0`. Those tags describe the predecessor app and must not be confused with the AC Race Lights v0.1.0 release.
