# Third-party notices

The Content Manager ZIP contains no third-party runtime library. AC Race Lights runtime code uses only CSP's host API and project-owned Lua modules.

Development and CI use:

- `fengari-node-cli` 0.1.0 and its `fengari` dependency, MIT License, copyright Benoit Giannangeli, Daurnimator, and Lua.org/PUC-Rio contributors.
- `luaparse` 0.3.1, MIT License, copyright Oskar Scholdstrom.

These packages are installed under `node_modules/`, which is Git-ignored and excluded from the installation archive. Their versions and transitive dependency integrity hashes are locked in `package-lock.json`.
