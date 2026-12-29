--!strict
-- A resource reservation with expiration and fencing tokens.
-- A stale asynchronous completion must never modify a newer lease.
local Lease = {}
export type State = { now: number, owner: number?, token: number, expires: number, commits: number }
function Lease.new(): State
    return {now=0, owner=nil, token=0, expires=0, commits=0}
end
function Lease.tick(s: State, delta: number)
    assert(delta >= 0)
    s.now += delta
    if s.owner ~= nil and s.now >= s.expires then s.owner = nil end
end
function Lease.acquire(s: State, actor: number): number?
    if s.owner ~= nil then return nil end
    s.token += 1
    s.owner = actor
    s.expires = s.now + 3
    return s.token
end
function Lease.complete(s: State, actor: number, token: number, broken: boolean?): boolean
    if s.owner ~= actor or (not broken and s.token ~= token) then return false end
    s.commits += 1
    s.owner = nil
    return true
end
return Lease
