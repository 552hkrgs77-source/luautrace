# LuauTrace

**Reproducible state-machine testing for Luau game systems.**

A failed randomized test should give a developer a small sequence they can replay, not an unexplained stack trace after thousands of actions. LuauTrace generates deterministic event sequences, checks application invariants, minimizes failing sequences and serializes counterexamples for regression tests. It has no runtime dependencies beyond Luau.

## Quick start

Install the official [Luau command-line tools](https://github.com/luau-lang/luau/releases). The project was tested with Luau 0.751. From the project root:

```sh
bash scripts/check.sh
luau examples/demo.luau
```

With a local tool installation, supply absolute paths:
```sh
LUAU=/path/to/luau LUAU_ANALYZE=/path/to/luau-analyze bash scripts/check.sh
```

Or run the commands directly on Windows:
```powershell
luau-analyze src/LuauTrace.luau examples/Ledger.luau examples/LedgerSpec.luau examples/Lease.luau examples/LeaseSpec.luau examples/demo.luau tests/run.luau
luau tests/run.luau
luau examples/demo.luau
```

### What a counterexample looks like

Real output from the included intentionally broken ledger implementation:

```text
Healthy ledger: 1000 generated scenarios, 100000 operations
Injected regression: balance_conservation (seed 1, original 13 steps, reduced 2 steps)
LT1
purchase    1    4
purchase    1    4
Counterexample reproduced against mutant; fixed version passes.
```

The actual export uses tabs. The second example reproduces a delayed completion accidentally accepted after a lease expires and is reacquired.

## Usage

Copy `src/LuauTrace.luau` into a project. With the CLI, require the module relative to your test file. In Roblox Studio, create a ModuleScript named LuauTrace, paste that file's contents, and require the ModuleScript from a **test-only** script. Do not run randomized tests on production servers or persistent player data.

```luau
local Trace = require("./src/LuauTrace")
local spec = {
    init = function()
        return {count = 0}
    end,
    generate = function(rng, index)
        return {op = "add", args = {rng:next(-4, 4)}}
    end,
    step = function(state, event)
        state.count = math.max(0, state.count + event.args[1])
        if state.count < 0 then
            return "negative_count"
        end
        return nil
    end,
}
local report = Trace.run(spec, {
    seed = 42, trials = 500, length = 50, shrinkBudget = 500,
})
if report.failure then
    print(report.failure.code)
    print(Trace.encode(report.minimal))
    error("State-machine test failed")
end
print(report.seeds, report.events)
```

## Features

- Seeded portable integer PRNG with rejection sampling.
- Generic typed state-machine interface, deterministic replay and early failure.
- Bounded deletion-based counterexample minimization; retains the same failure code.
- Strict versioned text codec; no execution of code in imported traces.
- Independent reference models for idempotent purchases and expiring leases.
- Tests covering corruption, counterexamples, state isolation, reproducibility, bounds and injected regressions.
- No network, external service, Roblox credentials or runtime dependency.

## Project layout

| Path | Purpose |
| --- | --- |
| `src/LuauTrace.luau` | Portable strict-typed core |
| `examples/Ledger*.luau` | Idempotent purchase example and independent model |
| `examples/Lease*.luau` | Expiration, fencing and stale completion example |
| `examples/demo.luau` | Working command-line demonstration |
| `tests/run.luau` | Automated regression tests |
| `docs/API.md` | API contract and limits |
| `scripts/check.sh` | Single command type checking, tests and demonstration |

## Verified status (v0.1.0)

30 automated tests passed under Luau CLI 0.751. The suite includes two 1,000-seed model-based campaigns of 100 actions each (200,000 generated operations combined); seed runs are not claimed to be unique test cases. The intentionally injected bugs are detected and their reduced traces replay against the broken version and pass against the corrected version. These are CLI checks of pure logic, not Roblox Studio integration tests, simulations of real Roblox networking or proofs of correctness.

The framework is an early independent project. No external adoption or production readiness is claimed. Contributions and reproducible bug reports are welcome.

## License

MIT. See [LICENSE](LICENSE).
