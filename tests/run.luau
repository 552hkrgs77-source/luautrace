--!strict
local T = require("../src/LuauTrace")
local ledger = require("../examples/LedgerSpec")
local count = 0
local function test(name: string, fn: () -> ())
    fn()
    count += 1
    print("PASS " .. name)
end
local function rejects(fn: () -> ())
    assert(not pcall(fn), "expected rejection")
end
local function event(op: string, ...: number): T.Event
    return {op=op,args={...}}
end
local spec: T.Spec<{a: boolean}> = {
    init=function() return {a=false} end,
    generate=function(rng, _)
        return event(if rng:next(0,1)==0 then "arm" else "check")
    end,
    step=function(state, e)
        if e.op == "arm" then state.a = true end
        if e.op == "check" and state.a then return "armed" end
        if e.op == "other" then return "unrelated" end
        return nil
    end,
}

test("known Park-Miller sequence", function()
    local r = T.rng(1)
    assert(r:next(1,1000000000) == 48271)
    assert(r:next(-1000000000,1000000000) == -817394207)
end)
test("deterministic RNG stream", function()
    local a,b = T.rng(99),T.rng(99)
    for _=1,1000 do assert(a:next(-8,8)==b:next(-8,8)) end
end)
test("bounds and all small outcomes reachable", function()
    local r=T.rng(7)
    local seen: {[number]: boolean} = {}
    for _=1,10000 do local n=r:next(-3,3); assert(n>=-3 and n<=3);seen[n]=true end
    for i=-3,3 do assert(seen[i]) end
end)
test("singleton ranges", function() assert(T.rng(10):next(-8,-8)==-8) end)
test("bad seeds rejected", function()
    for _,n in ipairs({0,-1,1.5,2147483647,math.huge,0/0}) do rejects(function() T.rng(n) end) end
end)
test("invalid RNG range rejected", function()
    rejects(function() T.rng(1):next(5,2) end)
    rejects(function() T.rng(1):next(0,1000000001) end)
end)
test("empty replay passes", function() assert(T.replay(spec,{})==nil) end)
test("first failing step", function()
    local f=T.replay(spec,{event("noop"),event("arm"),event("check"),event("other")})
    assert(f and f.step==3 and f.code=="armed")
end)
test("fresh state per replay", function()
    assert(T.replay(spec,{event("arm")})==nil)
    assert(T.replay(spec,{event("check")})==nil)
end)
test("minimization, stable code, no mutation", function()
    local original={event("noop"),event("arm"),event("noop"),event("check"),event("other")}
    local before=T.encode(original)
    local reduced,attempts=T.minimize(spec,original,100)
    assert(#reduced==2 and reduced[1].op=="arm" and reduced[2].op=="check" and attempts>0)
    assert(T.encode(original)==before)
    assert(T.replay(spec,{reduced[1]})==nil and T.replay(spec,{reduced[2]})==nil)
end)
test("zero shrink budget keeps failing prefix", function()
    local r,n=T.minimize(spec,{event("noop"),event("arm"),event("check"),event("noop")},0)
    assert(#r==3 and n==0)
end)
test("shrink attempt cap", function()
    local r,n=T.minimize(spec,{event("noop"),event("arm"),event("check")},1)
    assert(n==1 and T.replay(spec,r)~=nil)
end)
test("passing trace cannot be minimized", function()
    rejects(function() T.minimize(spec,{event("check")},1) end)
end)
test("run reproducible and replayable", function()
    local a,b=T.run(spec,{seed=42,length=20}),T.run(spec,{seed=42,length=20})
    assert(a.failure and b.failure and a.original and b.original and a.minimal)
    assert(a.seed==b.seed and a.events==b.events and T.encode(a.original)==T.encode(b.original))
    local f=T.replay(spec,T.decode(T.encode(a.minimal)))
    assert(f and f.code==a.failure.code)
end)
test("exact passing counts", function()
    local good: T.Spec<{}> ={init=function() return {} end,generate=function() return event("noop") end,step=function() return nil end}
    local r=T.run(good,{seed=2,trials=7,length=13})
    assert(r.seeds==7 and r.events==91 and r.failure==nil and r.original==nil)
end)
test("invalid run options", function()
    rejects(function() T.run(spec,{trials=0}) end)
    rejects(function() T.run(spec,{length=10001}) end)
    rejects(function() T.run(spec,{seed=2147483646,trials=2}) end)
    rejects(function() T.run(spec,{shrinkBudget=-1}) end)
end)
test("callback mutation doesn't alter event", function()
    local mutating: T.Spec<{}> ={init=function() return {} end,generate=function() return event("mutate",5) end,
        step=function(_,e) e.args[1]=100; return "fail" end}
    local r=T.run(mutating,{trials=1,length=1})
    assert(r.original and r.original[1].args[1]==5)
end)
test("detect non-deterministic failing replay", function()
    local calls=0
    local unstable: T.Spec<{}> ={init=function() return {} end,generate=function() return event("a") end,
        step=function() calls+=1; return if calls==1 then "fail" else nil end}
    rejects(function() T.run(unstable,{trials=1,length=1}) end)
end)
test("canonical text round-trip", function()
    local input={event("sample_1",0,-1000000000,1000000000),event("empty")}
    local encoded=T.encode(input)
    assert(encoded=="LT1\nsample_1\t0\t-1000000000\t1000000000\nempty\n")
    assert(T.encode(T.decode(encoded))==encoded and #T.decode("LT1\n")==0)
end)
test("reject malformed serialization", function()
    for _,s in ipairs({"LT2\n","LT1","LT1\n\n","LT1\nfoo\t01\n","LT1\nfoo\t-0\n","LT1\na-b\n","LT1\nfoo\t1.5\n","LT1\nfoo\t1000000001\n","LT1\nfoo\t\n","LT1\nfoo\t1e2\n","LT1\nfoo\r\n"}) do
        rejects(function() T.decode(s) end)
    end
end)
test("reject oversized serialization", function() rejects(function() T.decode(string.rep("x",2097153)) end) end)
test("reject huge event count", function() rejects(function() T.decode("LT1\n"..string.rep("x\n",10001)) end) end)
test("reject sparse and map args", function()
    rejects(function() T.encode({{op="x",args=({[1]=1,[3]=3} :: any)}}) end)
    rejects(function() T.encode({{op="x",args=({a=1} :: any)}}) end)
end)
test("reject invalid numeric args", function()
    for _,n in ipairs({0/0,math.huge,-math.huge,1.5,1000000001}) do rejects(function() T.encode({event("x",n)}) end) end
end)
test("replay validates suffix before mutation", function()
    rejects(function() T.replay(spec,{event("other"),event("bad-op")}) end)
end)
test("ledger: 1000 seeds, 100000 operations", function()
    local r=T.run(ledger(false),{trials=1000,length=100})
    assert(r.failure==nil and r.events==100000 and r.seeds==1000)
end)
test("ledger mutation detected and shrunk", function()
    local r=T.run(ledger(true),{trials=1000,length=100})
    assert(r.failure and r.failure.code=="balance_conservation" and r.minimal and #r.minimal==2)
    assert(T.replay(ledger(false),r.minimal)==nil)
    local f=T.replay(ledger(true),r.minimal)
    assert(f and f.code==r.failure.code)
    for _,e in ipairs(r.minimal) do assert(T.replay(ledger(true),{e})==nil) end
end)
local lease = require("../examples/LeaseSpec")
test("lease: 1000 seeds, 100000 operations",function()
    local r=T.run(lease(false),{trials=1000,length=100})
    assert(r.failure==nil and r.events==100000 and r.seeds==1000)
end)
test("stale asynchronous completion detected",function()
    local r=T.run(lease(true),{trials=1000,length=100})
    assert(r.failure and r.failure.code=="stale_completion" and r.minimal)
    assert(T.replay(lease(false),r.minimal)==nil)
    local f=T.replay(lease(true),r.minimal)
    assert(f and f.code=="stale_completion")
    for omit=1,#r.minimal do
        local smaller:T.Events={}
        for i,e in ipairs(r.minimal) do if i~=omit then table.insert(smaller,e) end end
        local result=T.replay(lease(true),smaller)
        assert(not result or result.code~="stale_completion")
    end
end)
test("expired lease boundary and delayed token regression fixture",function()
    local trace={event("acquire",1),event("advance",3),event("acquire",1),event("complete",1,1)}
    assert(T.replay(lease(false),trace)==nil)
    local f=T.replay(lease(true),trace)
    assert(f and f.code=="stale_completion" and f.step==4)
end)
print(string.format("%d tests passed",count))
