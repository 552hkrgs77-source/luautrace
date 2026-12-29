# Contributing to LuauTrace

Start by running `bash scripts/check.sh` with the official Luau CLI and analyzer on PATH. Report the Luau version, failing trace, expected invariant and actual output. Remove private IDs and application data before sharing a trace.

For code changes, add a deterministic regression case to `tests/run.luau`; demonstrate that it fails against the old implementation and passes with your fix. Keep the core dependency-free, strict typed, and usable as a standalone Roblox ModuleScript. Do not require live game credentials, network access, production data or community metrics. For API changes, update `docs/API.md` and provide an example.

The project accepts contributions under the MIT license. Keep third-party code and assets under compatible terms with proper attribution.
