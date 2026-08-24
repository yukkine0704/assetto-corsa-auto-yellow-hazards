# Changelog

All notable changes to AC Race Lights are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- AC Race Lights v0.1.0 release-candidate runtime and Content Manager package.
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
- Successful CSP 0.2.11 runtime compile/load smoke validation with the Kunos Mazda MX-5 Cup at Magione.

### Changed

- The repository's original Auto Yellow Hazards proof of concept has evolved into the broader AC Race Lights project. Existing historical Git tags remain predecessor history; no AC Race Lights release tag has been created yet.

## Predecessor history

The repository contains Auto Yellow Hazards tags `v0.1.0` through `v0.2.0`. Those tags describe the predecessor app and must not be confused with an AC Race Lights release. AC Race Lights will receive a distinct release strategy after in-game validation because the historical `v0.1.0` tag is already occupied.
