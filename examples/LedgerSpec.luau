--!strict
local Trace = require("../src/LuauTrace")
local Ledger = require("./Ledger")
type State = { actual: Ledger.State, expected: {[number]: number}, receipt: {[number]: number} }

local function makeSpec(broken: boolean): Trace.Spec<State>
    return {
        init = function(): State
            return {actual = Ledger.new(), expected = {}, receipt = {}}
        end,
        generate = function(rng: Trace.Rng, _step: number): Trace.Event
            return {op = "purchase", args = {rng:next(1, 8), rng:next(1, 5)}}
        end,
        step = function(s: State, e: Trace.Event): string?
            assert(e.op == "purchase" and #e.args == 2, "invalid ledger event")
            local receipt, item = e.args[1], e.args[2]
            local cost = item * 7
            -- Independent reference: derive total from unique owned items rather than debits.
            local total = 0
            for _, price in pairs(s.expected) do total += price end
            local accepted = false
            if s.receipt[receipt] then
                accepted = s.receipt[receipt] == item
            elseif not s.expected[item] and total + cost <= 100 then
                accepted = true
                s.expected[item] = cost
                s.receipt[receipt] = item
                total += cost
            end
            if Ledger.purchase(s.actual, receipt, item, cost, broken) ~= accepted then return "receipt_result" end
            if s.actual.balance ~= 100 - total then return "balance_conservation" end
            for id, _ in pairs(s.expected) do
                if not s.actual.owned[id] then return "missing_item" end
            end
            for id, _ in pairs(s.actual.owned) do
                if not s.expected[id] then return "unexpected_item" end
            end
            return nil
        end,
    }
end
return makeSpec
