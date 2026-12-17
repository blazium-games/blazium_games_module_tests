extends AutoworkTest

var _host: BlaziumGamesPackHost = null


func _before_each() -> void:
	_host = BlaziumGamesPackHost.new()
	_host.set_kind("sapi")


func _after_each() -> void:
	_host = null


func test_kind_getter_and_setter() -> void:
	assert_eq(_host.get_kind(), "sapi", "set_kind('sapi') should be reflected by get_kind()")
	_host.set_kind("lobby")
	assert_eq(_host.get_kind(), "lobby", "set_kind('lobby') should update get_kind()")


func test_data_store_crud_versioning_and_listing() -> void:
	_host.invoke("data.set", ["global", "alpha", "one"])
	assert_eq(_host.invoke("data.get", ["global", "alpha"]), "one", "data.get should return stored string")

	var versioned: Array = _host.invoke("data.get_versioned", ["global", "alpha"])
	assert_eq(versioned.size(), 2, "data.get_versioned should return [value, version]")
	assert_eq(versioned[0], "one", "versioned value should match")
	assert_eq(int(versioned[1]), 1, "initial write should have version 1")

	assert_true(bool(_host.invoke("data.cas", ["global", "alpha", 1, "two"])), "data.cas should succeed on matching version")
	assert_false(bool(_host.invoke("data.cas", ["global", "alpha", 1, "three"])), "data.cas should fail on stale version")
	assert_eq(_host.invoke("data.get", ["global", "alpha"]), "two", "value should reflect successful cas")

	var next_val: float = float(_host.invoke("data.incr", ["channel:live", "hits", 5]))
	assert_almost_eq(next_val, 5.0, 0.001, "data.incr should initialize from 0 + delta")
	assert_almost_eq(float(_host.invoke("data.incr", ["channel:live", "hits", 2.5])), 7.5, 0.001, "data.incr should accumulate delta")

	_host.invoke("data.set", ["global", "item_a", 10])
	_host.invoke("data.set", ["global", "item_b", 20])
	_host.invoke("data.set", ["global", "other", 30])

	var many: Dictionary = _host.invoke("data.get_many", ["global", ["item_a", "item_b", "missing"]])
	assert_eq(int(many["item_a"]), 10, "get_many should include item_a")
	assert_eq(int(many["item_b"]), 20, "get_many should include item_b")
	assert_null(many["missing"], "get_many should map missing keys to null")

	var listed: Array = _host.invoke("data.list", ["global", {"prefix": "item_", "limit": 10}])
	var rows: Array = listed[0]
	assert_eq(rows.size(), 2, "data.list with prefix should return matching keys")
	assert_eq(rows[0]["key"], "item_a", "data.list should sort keys ascending")
	assert_eq(rows[1]["key"], "item_b", "second sorted key should be item_b")

	var paged: Array = _host.invoke("data.list", ["global", {"prefix": "item_", "after": "item_a", "limit": 10}])
	assert_eq(paged[0].size(), 1, "data.list 'after' cursor should skip earlier keys")
	assert_eq(paged[0][0]["key"], "item_b", "paged key should be item_b")

	_host.invoke("data.delete", ["global", "item_a"])
	assert_null(_host.invoke("data.get", ["global", "item_a"]), "data.delete should remove key")


func test_data_store_error_paths() -> void:
	var no_scope: Dictionary = _host.invoke("data.get", [])
	assert_true(bool(no_scope.get("__raise", false)), "missing scope should raise error")

	var no_key: Dictionary = _host.invoke("data.get", ["global"])
	assert_true(bool(no_key.get("__raise", false)), "missing key should raise error")

	var bad_cas: Dictionary = _host.invoke("data.cas", ["global", "k", 1])
	assert_true(bool(bad_cas.get("__raise", false)), "cas with fewer than 4 args should raise error")

	var bad_op: Dictionary = _host.invoke("data.nonexistent", ["global", "k"])
	assert_true(bool(bad_op.get("__raise", false)), "unknown data op should raise error")


func test_callback_transaction_commit_and_rollback() -> void:
	_host.begin_callback()
	_host.invoke("data.set", ["lobby", "ephemeral", "rollback_me"])
	assert_eq(_host.invoke("data.get", ["lobby", "ephemeral"]), "rollback_me", "pending write should be visible inside callback")
	_host.rollback_callback()
	assert_null(_host.invoke("data.get", ["lobby", "ephemeral"]), "rollback_callback should discard pending writes")

	_host.begin_callback()
	_host.invoke("data.set", ["lobby", "persisted", "keep_me"])
	_host.commit_callback()
	assert_eq(_host.invoke("data.get", ["lobby", "persisted"]), "keep_me", "commit_callback should persist pending writes")


func test_board_operations_and_lobby_board_allowlist() -> void:
	_host.invoke("board.submit", ["highscores", 100, {"user": "alice", "mode": "best"}])
	_host.invoke("board.submit", ["highscores", 40, {"user": "alice", "mode": "best"}])
	_host.invoke("board.submit", ["highscores", 250, {"user": "bob", "mode": "best"}])
	_host.invoke("board.submit", ["highscores", 50, {"user": "carol", "mode": "sum"}])
	_host.invoke("board.submit", ["highscores", 25, {"user": "carol", "mode": "sum"}])

	assert_eq(int(_host.invoke("board.count", ["highscores"])), 3, "board should have 3 unique users")

	var top: Array = _host.invoke("board.top", ["highscores", 2])
	assert_eq(top.size(), 2, "board.top(2) should return 2 entries")
	assert_eq(top[0]["user"], "bob", "rank 1 should be bob")
	assert_almost_eq(float(top[0]["score"]), 250.0, 0.001, "bob score should be 250")
	assert_eq(top[1]["user"], "alice", "rank 2 should be alice")
	assert_almost_eq(float(top[1]["score"]), 100.0, 0.001, "best mode should keep 100 over 40")

	var carol_rank: Array = _host.invoke("board.rank", ["highscores", "carol"])
	assert_eq(int(carol_rank[0]), 3, "carol should be rank 3")
	assert_almost_eq(float(carol_rank[1]), 75.0, 0.001, "sum mode should accumulate 50 + 25 = 75")

	var missing_rank: Array = _host.invoke("board.rank", ["highscores", "nobody"])
	assert_null(missing_rank[0], "missing user rank should be null")

	var around: Array = _host.invoke("board.around", ["highscores", "alice", 1])
	assert_gt(around.size(), 0, "board.around should return entries")

	_host.invoke("board.reset", ["highscores"])
	assert_eq(int(_host.invoke("board.count", ["highscores"])), 0, "board.reset should clear entries")

	# Lobby mode with declared boards rejects undeclared board names.
	_host.set_kind("lobby")
	_host.set_boards(PackedStringArray(["declared_board"]))
	_host.invoke("board.submit", ["declared_board", 10, {}])
	assert_eq(int(_host.invoke("board.count", ["declared_board"])), 1, "declared board should accept submits")
	var undeclared: Dictionary = _host.invoke("board.submit", ["secret_board", 10, {}])
	assert_true(bool(undeclared.get("__raise", false)), "undeclared lobby board should raise error")
	assert_eq(undeclared["err"]["code"], "not_declared", "undeclared board error code should be not_declared")


func test_secrets_config_items_and_json() -> void:
	_host.set_secret("api_key", "shh-value")
	assert_eq(_host.invoke("secrets.get", ["api_key"]), "shh-value", "secrets.get should return configured secret")
	assert_null(_host.invoke("secrets.get", ["missing"]), "missing secret should return null")
	assert_true(bool(_host.invoke("secrets.get", []).get("__raise", false)), "secrets.get without name should raise")

	_host.set_config_value("max_turns", 9)
	assert_eq(int(_host.invoke("config.get", ["max_turns"])), 9, "config.get should return configured value")
	assert_eq(_host.invoke("config.get", ["unset_key", "fallback"]), "fallback", "config.get should return default when unset")

	_host.invoke("items.grant", ["sword_01", 1])
	_host.invoke("items.grant", ["shield_01", 1])
	var owned: Array = _host.invoke("items.list", [])
	assert_eq(owned.size(), 2, "items.list should return granted items")
	assert_has(owned, "sword_01", "items.list should contain sword_01")

	var encoded: String = str(_host.invoke("std.json.encode", [{"a": 1}]))
	var decoded: Dictionary = _host.invoke("std.json.decode", [encoded])
	assert_eq(int(decoded["a"]), 1, "std.json encode/decode should round-trip")


func test_crypto_time_random_validate_and_ratelimit() -> void:
	assert_eq(
		_host.invoke("std.crypto.sha256", ["abc"]),
		"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
		"sha256('abc') should match standard digest"
	)
	var mac: String = str(_host.invoke("std.crypto.hmac_sha256", ["key", "data"]))
	assert_eq(mac.length(), 64, "hmac_sha256 should return 64-char hex digest")
	assert_true(bool(_host.invoke("std.crypto.hmac_sha256", ["only_key"]).get("__raise", false)), "hmac_sha256 with 1 arg should raise")

	assert_eq(str(_host.invoke("std.crypto.uuid", [])).length(), 32, "uuid should return 32 hex chars")
	assert_eq(str(_host.invoke("std.crypto.random_hex", [8])).length(), 16, "random_hex(8) should return 16 hex chars")
	assert_true(bool(_host.invoke("std.crypto.equal", ["same", "same"])), "crypto.equal should return true for equal strings")
	assert_false(bool(_host.invoke("std.crypto.equal", ["same", "diff"])), "crypto.equal should return false for different strings")

	var b64: String = str(_host.invoke("std.crypto.base64_encode", ["blazium"]))
	assert_eq(_host.invoke("std.crypto.base64_decode", [b64]), "blazium", "base64 encode/decode should round-trip")

	_host.invoke("t.clock.set", [1700000000])
	assert_eq(int(_host.invoke("std.time.now", [])), 1700000000, "t.clock.set should update std.time.now")
	assert_eq(int(_host.invoke("std.time.now_ms", [])), 1700000000000, "std.time.now_ms should be seconds * 1000")
	_host.invoke("t.clock.advance", [60])
	assert_eq(int(_host.invoke("t.clock.now", [])), 1700000060, "t.clock.advance should add seconds")
	assert_eq(int(_host.invoke("std.time.add_days", [1700000000, 2])), 1700000000 + 2 * 86400, "add_days should add 86400 * days")

	assert_null(_host.invoke("std.random.pick", [1, []]), "random.pick on empty array should return null")
	assert_eq(_host.invoke("std.random.pick", [1, ["x", "y"]]), "x", "random.pick should deterministically return first element")
	assert_almost_eq(float(_host.invoke("std.random.float", [])), 0.5, 0.001, "random.float should return 0.5")

	var ok_verdict: Array = _host.invoke("std.validate", [10, {"type": "number", "min": 5}])
	assert_true(bool(ok_verdict[0]), "number >= min should validate")
	var bad_verdict: Array = _host.invoke("std.validate", [2, {"type": "number", "min": 5}])
	assert_false(bool(bad_verdict[0]), "number < min should fail validation")
	var bad_type: Array = _host.invoke("std.validate", [123, {"type": "string"}])
	assert_false(bool(bad_type[0]), "int against string schema should fail validation")

	assert_true(bool(_host.invoke("std.ratelimit", ["rl_key", 2, 60])), "first call within limit should pass")
	assert_true(bool(_host.invoke("std.ratelimit", ["rl_key", 2, 60])), "second call within limit should pass")
	assert_false(bool(_host.invoke("std.ratelimit", ["rl_key", 2, 60])), "third call over limit should fail")


func test_lobby_and_unknown_invoke() -> void:
	_host.set_kind("lobby")
	assert_eq(_host.invoke("user.get_id", []), "player", "user.get_id should return 'player'")
	assert_true(bool(_host.invoke("lobby.ban", ["griefer"])), "lobby.ban should return true")
	assert_false(bool(_host.invoke("lobby.is_banned", ["griefer"])), "dummy lobby.is_banned should return false")
	assert_true(bool(_host.invoke("lobby.start_timer", [5, "on_timeout"])), "lobby.start_timer should return true")

	var members: Array = _host.invoke("lobby.get_members", [])
	assert_eq(members, ["player"], "lobby.get_members should return default member list")

	var sapi_res: Dictionary = _host.invoke("sapi.call", ["hello", {}])
	assert_true(bool(sapi_res.get("ok", false)), "sapi.call should return ok=true")
	assert_eq(int(sapi_res.get("status", 0)), 200, "sapi.call should return status=200")

	var unknown: Dictionary = _host.invoke("no.such.call", [])
	assert_true(bool(unknown.get("__raise", false)), "unknown invoke name should raise error")
