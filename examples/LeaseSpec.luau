--!strict
local T = require("../src/LuauTrace")
local Lease = require("./Lease")
type Model = {actual: Lease.State, time: number, seq: number, commits: number,
    reservation: {actor: number, expires: number, generation: number}?, issued: {[number]: {number}}}

return function(broken: boolean): T.Spec<Model>
    return {
        init = function(): Model
            return {actual=Lease.new(),time=0,seq=0,commits=0,reservation=nil,issued={{},{}}}
        end,
        generate = function(rng: T.Rng, _): T.Event
            local kind = rng:next(1,3)
            if kind==1 then return {op="advance",args={rng:next(1,4)}} end
            if kind==2 then return {op="acquire",args={rng:next(1,2)}} end
            -- Pick newest or oldest previously-issued token for actor:
            return {op="complete",args={rng:next(1,2),rng:next(1,2)}}
        end,
        step = function(m: Model,e: T.Event): string?
            local active=m.reservation
            if e.op=="advance" then
                m.time+=e.args[1]
                if active and active.expires<=m.time then m.reservation=nil end
                Lease.tick(m.actual,e.args[1])
            elseif e.op=="acquire" then
                local actor=e.args[1]
                local wanted: number?=nil
                if not active then
                    m.seq+=1
                    m.reservation={actor=actor,expires=m.time+3,generation=m.seq}
                    table.insert(m.issued[actor],m.seq)
                    wanted=m.seq
                end
                if Lease.acquire(m.actual,actor)~=wanted then return "acquire_result" end
            elseif e.op=="complete" then
                local actor=e.args[1]
                local issued=m.issued[actor]
                if #issued==0 then return nil end
                local token=issued[if e.args[2]==1 then 1 else #issued]
                local wanted=active~=nil and active.actor==actor and active.generation==token
                if wanted then m.commits+=1;m.reservation=nil end
                if Lease.complete(m.actual,actor,token,broken)~=wanted then return "stale_completion" end
            else
                error("unknown lease event")
            end
            local expected=m.reservation
            if m.actual.owner~=(if expected then expected.actor else nil) or
                m.actual.now~=m.time or m.actual.commits~=m.commits or m.actual.token~=m.seq then return "state_divergence" end
            return nil
        end,
    }
end
