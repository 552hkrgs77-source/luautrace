--!strict
-- Example server-side purchase domain. Pure logic, not a live DataStore.
local Ledger = {}
export type State = { balance: number, receipts: {[number]: number}, owned: {[number]: boolean} }
function Ledger.new(): State
    return {balance = 100, receipts = {}, owned = {}}
end
function Ledger.purchase(state: State, receipt: number, item: number, cost: number, broken: boolean?): boolean
    if state.receipts[receipt] ~= nil then
        if broken and state.receipts[receipt] == item and state.balance >= cost then
            state.balance -= cost -- deliberately injected duplicate-debit regression
        end
        return state.receipts[receipt] == item
    end
    if state.owned[item] or cost < 1 or state.balance < cost then return false end
    state.balance -= cost
    state.receipts[receipt] = item
    state.owned[item] = true
    return true
end
return Ledger
