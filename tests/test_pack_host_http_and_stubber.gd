extends AutoworkTest

var _host: BlaziumGamesPackHost = null
var _stubber: AutoworkStubber = null


func _before_each() -> void:
	_host = BlaziumGamesPackHost.new()
	_host.set_kind("sapi")
	_stubber = AutoworkStubber.new()


func _after_each() -> void:
	if _host != null:
		_host.set_stubber(null)
	if _stubber != null:
		_stubber.clear()
	_stubber = null
	_host = null


func test_http_default_and_custom_reply() -> void:
	var default_reply: Dictionary = _host.invoke("api.http", ["https://example.test/ping"])
	assert_true(bool(default_reply.get("ok", false)), "default api.http should return ok=true")
	assert_eq(int(default_reply.get("status", 0)), 200, "default api.http should return status 200")

	_host.set_http_reply({
		"ok": true,
		"status": 201,
		"body": "{\"created\":true}",
		"headers": {"x-test": "1"},
		"json": {"created": true},
	})
	var custom: Dictionary = _host.invoke("api.http", [{"url": "https://example.test/create"}])
	assert_eq(int(custom.get("status", 0)), 201, "set_http_reply should override status")
	assert_eq(custom["json"]["created"], true, "set_http_reply should override json payload")


func test_http_allowlist_enforcement() -> void:
	_host.set_kind("lobby")
	_host.set_http_allow(PackedStringArray(), false)
	var disabled: Dictionary = _host.invoke("system.http_request", ["https://good.test/api"])
	assert_true(bool(disabled.get("__raise", false)), "system.http_request when disabled should raise")
	assert_eq(disabled["err"]["code"], "http_disabled", "disabled http should return http_disabled code")

	_host.set_http_allow(PackedStringArray(["good.test"]), true)
	var allowed: Dictionary = _host.invoke("system.http_request", ["https://good.test/v1/items"])
	assert_eq(int(allowed.get("status", 0)), 200, "allowed host should succeed with 200")

	var denied: Dictionary = _host.invoke("system.http_request", ["https://evil.test/steal"])
	assert_true(bool(denied.get("__raise", false)), "disallowed host should raise")
	assert_eq(denied["err"]["code"], "not_declared", "disallowed host should return not_declared code")


func test_http_callback_hook_in_lobby_eval() -> void:
	_host.set_kind("lobby")
	_host.set_http_allow(PackedStringArray(["hook.test"]), true)
	_host.set_http_reply({"ok": true, "status": 202, "body": "accepted", "headers": {}, "json": {}})

	var src := """
local saw_cb = false
local cb_status = 0
local res = system.http_request("https://hook.test/notify", {}, "{}", function(reply)
	saw_cb = true
	cb_status = reply.status
end)
t.ok(saw_cb, "system.http_request should invoke callback hook")
t.eq(cb_status, 202, "callback should receive configured HTTP status")
t.eq(res.status, 202, "return value should match configured HTTP status")
"""
	var result: Dictionary = _host.eval(src)
	assert_true(bool(result.get("ok", false)), "lobby eval with HTTP callback should succeed")
	assert_eq(int(result.get("failed", -1)), 0, "all Luau assertions should pass")
	assert_eq(int(result.get("passed", 0)), 3, "expected 3 passing Luau assertions")


func test_autowork_stubber_overrides_and_restores() -> void:
	var forced := {"ok": true, "status": 418, "body": "teapot", "headers": {}, "json": {}}
	_stubber.set_return(_host, &"api.http", forced)
	_stubber.set_return(_host, &"secrets.get", "stubbed-secret")
	_host.set_stubber(_stubber)

	var reply: Dictionary = _host.invoke("api.http", ["https://example.test/brew"])
	assert_eq(int(reply.get("status", 0)), 418, "AutoworkStubber should override api.http invoke")
	assert_eq(_host.invoke("secrets.get", ["any_key"]), "stubbed-secret", "AutoworkStubber should override secrets.get")

	var eval_res: Dictionary = _host.eval("""
local r = api.http({ url = "https://example.test/brew" })
t.eq(r.status, 418, "eval should see stubbed api.http status")
t.eq(secrets.get("any_key"), "stubbed-secret", "eval should see stubbed secret")
""")
	assert_true(bool(eval_res.get("ok", false)), "eval with stubber should succeed")
	assert_eq(int(eval_res.get("failed", -1)), 0, "stubbed eval assertions should pass")
	assert_eq(int(eval_res.get("passed", 0)), 2, "expected 2 passing stubbed assertions")

	_stubber.clear()
	var restored: Dictionary = _host.invoke("api.http", ["https://example.test/brew"])
	assert_eq(int(restored.get("status", 0)), 200, "clearing stubber should restore default api.http reply")
