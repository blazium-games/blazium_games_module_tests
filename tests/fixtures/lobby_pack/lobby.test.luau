-- Fixture tests for Scripted Lobby pack host
t.eq(User.get_id(), "player", "default user id is player")
User.set_data("role", "captain")
t.eq(User.get_data("role"), "captain", "User set_data/get_data round-trips")

data.lobby:set("round", 3)
t.eq(data.lobby:get("round"), 3, "data.lobby stores values in memory")

local broadcast_res = Lobby.broadcast({ msg = "ready" })
t.eq(broadcast_res.players, 1, "Lobby.broadcast returns player count")

local members = Lobby.get_members()
t.eq(#members, 1, "Lobby.get_members returns default member")
t.eq(Lobby.is_banned("player"), false, "Lobby.is_banned returns false")
t.eq(Lobby.start_timer(10, "on_round_end"), true, "Lobby.start_timer returns true")

local sapi_cb_called = false
local sapi_res = sapi.call("hello", { ok = true }, function(res)
	sapi_cb_called = res.ok == true
end)
t.ok(sapi_res.ok, "sapi.call succeeds in memory")
t.ok(sapi_cb_called, "sapi.call invokes callback hook")

local read_cb_called = false
local read_res = sapi.read("global", "k", "player", function(res)
	read_cb_called = res.status == 200
end)
t.eq(read_res.status, 200, "sapi.read returns 200")
t.ok(read_cb_called, "sapi.read invokes callback hook")
