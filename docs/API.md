# API and contracts

## Event format

`{op: string, args: {number}}`. Operation identifiers match ASCII letters/underscore followed by letters, digits or underscore, at most 64 characters. Arguments are dense arrays of up to 16 signed integers between -1,000,000,000 and 1,000,000,000. Use numeric identifiers or explicit operation names to keep events compact and serializable.

## Specification

`Spec<S>` uses an arbitrary caller-owned state type:
- `init(): S` constructs a brand-new isolated state.
- `generate(rng, step): Event` produces an event. Generation is deliberately independent of current state; invalid domain operations should be modeled as no-ops or rejected requests. Only use the provided seeded RNG.
- `step(state, event): string?` executes the real code under test and checks desired properties; return nil for pass or a stable nonempty failure identifier for failure. Use stable codes such as `balance_conservation` instead of stack traces or variable error text. Test callbacks may mutate their supplied state, but must not mutate global data, yield, start tasks, or perform I/O. They should be deterministic. Unexpected callback exceptions propagate as test setup/runtime errors; they are not shrinkable failure identifiers.

Use a separate, independent specification or mathematical invariant. Simply running the same implementation twice will not expose shared logic errors.

## Functions

- `rng(seed)`: integer seed from 1 through 2,147,483,646. `rng:next(low, high)` samples inclusive bounds within ±1 billion, with rejection sampling. Not cryptographically secure.
- `run(spec, {seed=1,trials=100,length=100,shrinkBudget=500})`: runs successive seeds. Stops at the first returned failure. `seeds` counts attempted trials and `events` counts generated events sent to the system under test, excluding shrink/replay evaluations. On failure also returns `failure`, `seed`, `original`, `minimal`, and `shrinkAttempts`. A failing run is rechecked for deterministic reproduction before shrinking. Passing runs have no failure fields.
- `replay(spec, events)`: validates and copies the full input, creates a fresh state, returns first `{code,step}` or nil. Does not mutate user event tables.
- `minimize(spec, events, budget)`: requires a failing trace. Removes chunks, then attempts smaller contiguous deletions, retaining the same failure code. Returns reduced events and number of shrink attempts. Different failure IDs are rejected. Budget 0 preserves failing prefix. If completed before budget exhaustion, the output is single-deletion-minimal, not necessarily a globally shortest sequence. No argument shrinking yet.
- `encode(events)` / `decode(text)`: canonical LF-terminated trace with LT1 header and tab-delimited operation and numeric fields. Maximum 10,000 events and 2 MiB. Malformed input raises an error; no eval or dynamic loading.

## Regression workflow

1. Run randomized scenarios locally. Keep a test fixture from the returned minimal trace.
2. Write an independent deterministic replay test using that fixture and the corrected implementation.
3. Re-run the suite and demo after changes.
4. For Roblox systems, also run engine-specific integration tests in Studio with isolated test data. Model actual RemoteEvent/network messages only in an authorized test place; a successful CLI run does not prove real replication or persistence.

## Performance and limits

A campaign supports at most one million seeds per call and 10,000 generated events per seed; choose bounded values to match CPU time. Minimize up to 100,000 attempts, each replaying a fresh scenario. Typical tests should use a much smaller budget. There are no background threads; call only from your test environment. Set explicit timeouts in your test runner for untrusted or unexpectedly expensive specifications.

## Roadmap

- Injectable stateful generator/precondition support.
- Argument shrinking, mutation hooks and trace corpus runner.
- Roblox Studio integration adapter with isolated event scheduling and no live DataStore writes.
- Engine integration testing and measured performance on representative projects.
