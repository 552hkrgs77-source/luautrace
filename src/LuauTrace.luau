--!strict
-- LuauTrace: deterministic state-machine tests, no Roblox engine dependencies.
local Trace = {}

export type Event = { op: string, args: {number} }
export type Events = {Event}
export type Rng = { next: (self: Rng, low: number, high: number) -> number }
export type Spec<S> = {
    init: () -> S,
    generate: (rng: Rng, step: number) -> Event,
    step: (state: S, event: Event) -> string?,
}
export type Failure = { code: string, step: number }
export type Report = {
    seeds: number,
    events: number,
    failure: Failure?,
    seed: number?,
    original: Events?,
    minimal: Events?,
    shrinkAttempts: number,
}
export type Options = { seed: number?, trials: number?, length: number?, shrinkBudget: number? }

local MOD = 2147483647
local MAX_EVENTS = 10000
local MAX_BYTES = 2 * 1024 * 1024
local function int(n: number, lo: number, hi: number, name: string)
    assert(type(n) == "number" and n % 1 == 0 and n >= lo and n <= hi, name .. " out of range")
end

function Trace.rng(seed: number): Rng
    int(seed, 1, MOD - 1, "seed")
    local state = seed
    return {
        next = function(_self: Rng, low: number, high: number): number
            int(low, -1000000000, 1000000000, "low")
            int(high, low, 1000000000, "high")
            local span = high - low + 1
            local limit = (MOD - 1) - (MOD - 1) % span
            -- Rejection sampling avoids modulo bias; multiplication stays below 2^53.
            repeat
                state = (state * 48271) % MOD
            until state - 1 < limit
            return low + (state - 1) % span
        end,
    }
end

local function validateArray(t: {any}, countLimit: number, label: string)
    assert(type(t) == "table" and #t <= countLimit, label .. " is not a bounded array")
    local count = 0
    for k in pairs(t) do
        assert(type(k) == "number" and k % 1 == 0 and k >= 1 and k <= #t, label .. " must be dense")
        count += 1
    end
    assert(count == #t, label .. " contains holes")
end

local function copyEvent(e: Event): Event
    assert(type(e) == "table" and type(e.op) == "string" and #e.op <= 64 and
        string.match(e.op, "^[%a_][%w_]*$") ~= nil, "invalid event operation")
    validateArray(e.args, 16, "args")
    local args: {number} = {}
    for i, n in ipairs(e.args) do
        int(n, -1000000000, 1000000000, "arg")
        args[i] = n
    end
    return { op = e.op, args = args }
end

function Trace.replay<S>(spec: Spec<S>, events: Events): Failure?
    validateArray(events, MAX_EVENTS, "events")
    -- Check the entire trace before executing even a failing prefix.
    local checked: Events = {}
    for i, event in ipairs(events) do checked[i] = copyEvent(event) end
    local state = spec.init()
    for i, event in ipairs(checked) do
        local code = spec.step(state, event)
        if code ~= nil then
            assert(type(code) == "string" and #code > 0, "step must return nil or a nonempty failure code")
            return { code = code, step = i }
        end
    end
    return nil
end

-- Keep only deletion candidates that reproduce the same stable failure code.
-- The result is deletion-minimal if the attempt budget permits; not globally shortest.
function Trace.minimize<S>(spec: Spec<S>, events: Events, budget: number): (Events, number)
    int(budget, 0, 100000, "shrink budget")
    local first = Trace.replay(spec, events)
    assert(first ~= nil, "cannot minimize a passing trace")
    local current: Events = {}
    for i = 1, first.step do current[i] = copyEvent(events[i]) end
    local partitions = 2
    local attempts = 0
    while #current > 0 and attempts < budget do
        local width = math.ceil(#current / partitions)
        local changed = false
        for start = 1, #current, width do
            if attempts >= budget then break end
            local candidate: Events = {}
            for i, event in ipairs(current) do
                if i < start or i >= start + width then table.insert(candidate, event) end
            end
            attempts += 1
            local failure = Trace.replay(spec, candidate)
            if failure and failure.code == first.code then
                current = {}
                for i = 1, failure.step do current[i] = candidate[i] end
                partitions = math.max(2, partitions - 1)
                changed = true
                break
            end
        end
        if not changed then
            if partitions >= #current then break end
            partitions = math.min(#current, partitions * 2)
        end
    end
    return current, attempts
end

function Trace.run<S>(spec: Spec<S>, options: Options?): Report
    local o: Options = options or {}
    local seed, trials, length, budget = o.seed or 1, o.trials or 100, o.length or 100, o.shrinkBudget or 500
    int(seed, 1, MOD - 1, "seed")
    int(trials, 1, 1000000, "trials")
    int(length, 1, MAX_EVENTS, "length")
    int(budget, 0, 100000, "shrink budget")
    assert(seed + trials - 1 < MOD, "seed range exceeds generator domain")
    local count = 0
    for trial = 1, trials do
        local trialSeed = seed + trial - 1
        local rng = Trace.rng(trialSeed)
        local events: Events = {}
        local state = spec.init()
        for i = 1, length do
            local event = copyEvent(spec.generate(rng, i))
            table.insert(events, event)
            count += 1
            local code = spec.step(state, copyEvent(event))
            if code ~= nil then
                assert(type(code) == "string" and #code > 0, "invalid failure code")
                local failure = Trace.replay(spec, events)
                assert(failure and failure.code == code and failure.step == i, "non-deterministic specification")
                local minimal, attempts = Trace.minimize(spec, events, budget)
                return {
                    seeds = trial, events = count, failure = failure, seed = trialSeed,
                    original = events, minimal = minimal, shrinkAttempts = attempts,
                }
            end
        end
    end
    return { seeds = trials, events = count, shrinkAttempts = 0 }
end

-- Strict, portable text format for committing counterexamples to a test repository.
function Trace.encode(events: Events): string
    validateArray(events, MAX_EVENTS, "events")
    local lines = {"LT1"}
    for _, event in ipairs(events) do
        local e = copyEvent(event)
        local fields = {e.op}
        for _, n in ipairs(e.args) do table.insert(fields, string.format("%d", n)) end
        table.insert(lines, table.concat(fields, "\t"))
    end
    local result = table.concat(lines, "\n") .. "\n"
    assert(#result <= MAX_BYTES, "trace too large")
    return result
end

function Trace.decode(data: string): Events
    assert(type(data) == "string" and #data <= MAX_BYTES, "trace too large")
    assert(string.sub(data, 1, 4) == "LT1\n" and string.sub(data, -1) == "\n", "invalid trace header or terminator")
    local lines = string.split(data, "\n")
    local events: Events = {}
    assert(#lines - 2 <= MAX_EVENTS, "too many events")
    for i = 2, #lines - 1 do
        local fields = string.split(lines[i], "\t")
        local args: {number} = {}
        assert(#fields <= 17, "too many arguments")
        for j = 2, #fields do
            assert(string.match(fields[j], "^%-?%d+$"), "invalid integer")
            local n = tonumber(fields[j])
            assert(n ~= nil, "invalid number")
            int(n, -1000000000, 1000000000, "arg")
            assert(string.format("%d", n) == fields[j], "noncanonical integer")
            table.insert(args, n)
        end
        table.insert(events, copyEvent({op = fields[1], args = args}))
    end
    return events
end

return Trace
