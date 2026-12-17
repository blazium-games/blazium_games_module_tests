-- Fixture tests for Scripted API pack host
t.eq(std.crypto.sha256("abc"), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad", "sha256 matches RFC vector")

local start_time = std.time.now()
t.clock.advance(12)
t.eq(std.time.now(), start_time + 12, "clock advances deterministically")

data.global:set("counter", 41)
local next_val = data.global:incr("counter", 1)
t.eq(next_val, 42, "data.global incr updates counter")
t.eq(data.global:get("counter"), 42, "data.global get reflects incremented value")

local b = board("fixture_scores")
b:submit(250, { user = "alice", mode = "best" })
t.eq(b:count(), 1, "board tracks submitted entry")

local reply = api.http({ url = "https://example.test/fixture" })
t.eq(reply.status, 200, "api.http returns in-memory reply")

t.eq(os, nil, "sandbox hides os library")
t.eq(debug, nil, "sandbox hides debug library")
t.eq(loadstring, nil, "sandbox hides loadstring")

local logic = {
	handler = function(req)
		return 200, { echo = req.ping }
	end,
}
local status, body = t.call(logic, { ping = "pong" })
t.eq(status, 200, "t.call returns handler status")
t.eq(body.echo, "pong", "t.call returns handler body")
