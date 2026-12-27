extends AutoworkTest

var _bg: Object = null


func _before_each() -> void:
	_bg = Engine.get_singleton("BlaziumGames")
	if _bg != null:
		_bg.shutdown()
		_bg.restore_session("")


func _after_each() -> void:
	if _bg != null:
		_bg.restore_session("")
		_bg.shutdown()
	_bg = null


func test_singleton_and_classdb_registration() -> void:
	assert_true(Engine.has_singleton("BlaziumGames"), "BlaziumGames singleton should be registered")
	assert_not_null(_bg, "BlaziumGames singleton instance should not be null")
	assert_true(ClassDB.class_exists("BlaziumGames"), "BlaziumGames class should exist in ClassDB")
	assert_true(ClassDB.class_exists("BlaziumGamesPackHost"), "BlaziumGamesPackHost class should exist in ClassDB")
	assert_true(ClassDB.can_instantiate("BlaziumGamesPackHost"), "BlaziumGamesPackHost should be instantiable")

	assert_true(ProjectSettings.has_setting("blazium_games/redistributable"), "redistributable project setting should be registered")
	assert_true(ProjectSettings.has_setting("blazium_games/chauffeur"), "chauffeur project setting should be registered")
	assert_eq(str(ProjectSettings.get_setting("blazium_games/chauffeur")), "chauffeur", "default chauffeur command should be 'chauffeur'")


func test_editor_plugin_classdb_when_tools_enabled() -> void:
	if ClassDB.class_exists("BlaziumGamesEditorPlugin"):
		assert_true(
			ClassDB.is_parent_class("BlaziumGamesEditorPlugin", "EditorPlugin"),
			"BlaziumGamesEditorPlugin should inherit EditorPlugin"
		)
	else:
		# Non-editor builds do not register editor plugins; verify cleanly without failing.
		assert_false(Engine.is_editor_hint(), "EditorPlugin should exist when running in editor")


func test_signals_exist() -> void:
	assert_has_signal(_bg, "connection_changed", "BlaziumGames should declare connection_changed signal")
	assert_has_signal(_bg, "user_changed", "BlaziumGames should declare user_changed signal")


func test_symbol_names_and_probe_when_library_absent() -> void:
	var names: PackedStringArray = _bg.symbol_names()
	assert_gt(names.size(), 0, "symbol_names() should expose flat SDK exports")
	assert_true(names.has("BlaziumAPI_InitFlat"), "symbol_names should include BlaziumAPI_InitFlat")
	assert_true(names.has("BlaziumAPI_RequestToken"), "symbol_names should include BlaziumAPI_RequestToken")
	assert_true(names.has("BlaziumAPI_RunCallbacks"), "symbol_names should include BlaziumAPI_RunCallbacks")
	assert_true(names.has("blazium_ownership_verify"), "symbol_names should include blazium_ownership_verify")
	assert_true(names.has("blazium_ownership_sign"), "symbol_names should include blazium_ownership_sign")

	if _bg.is_library_loaded():
		pass_test("Native redistributable is present; skipping absent-library probe checks")
		return

	var probe: Dictionary = _bg.probe_symbols()
	assert_eq(probe.size(), names.size(), "probe_symbols should report status for every bound symbol")
	assert_eq(probe.get("BlaziumAPI_InitFlat", ""), "library not loaded", "InitFlat should report library not loaded")
	assert_eq(probe.get("BlaziumAPI_RequestToken", ""), "library not loaded", "RequestToken should report library not loaded")


func test_lifecycle_when_library_absent() -> void:
	if _bg.is_library_loaded():
		pass_test("Native redistributable is present; skipping absent-library lifecycle checks")
		return

	assert_false(_bg.is_ready(), "is_ready should be false before init")
	assert_false(_bg.is_server(), "is_server should be false before init_server")
	assert_false(_bg.logged_on(), "logged_on should be false when not initialized")

	assert_eq(_bg.init(), "FailedGeneric", "init() without redistributable should return FailedGeneric")
	assert_false(_bg.is_ready(), "is_ready should remain false after failed init")

	assert_eq(_bg.init_server(7777, "1.0.0"), "FailedGeneric", "init_server() without redistributable should return FailedGeneric")
	assert_false(_bg.is_server(), "is_server should remain false after failed init_server")

	# Safe no-ops when not initialized.
	_bg.poll()
	_bg.forget_tokens()
	_bg.shutdown()
	assert_false(_bg.is_ready(), "is_ready should remain false after shutdown")


func test_user_profile_getters_when_not_ready() -> void:
	assert_eq(_bg.user_uid(), "", "user_uid should be empty when not initialized")
	assert_eq(_bg.display_name(), "", "display_name should be empty when not initialized")
	assert_eq(_bg.avatar_url(), "", "avatar_url should be empty when not initialized")
	assert_eq(_bg.username(), "", "username should be empty when not initialized")
	assert_eq(_bg.game_uid(), "", "game_uid should be empty when not initialized")


func test_connect_session_state_helpers_offline() -> void:
	if _bg.is_library_loaded():
		pass_test("Native redistributable is present; skipping offline connect session checks")
		return

	var initial_state: Dictionary = _bg.login_state()
	assert_typeof(initial_state, TYPE_DICTIONARY, "login_state should return a Dictionary")
	assert_eq(initial_state.get("state", ""), "idle", "initial connect login_state should be idle")
	assert_eq(_bg.export_session(), "", "export_session should be empty initially")

	var restored: Dictionary = _bg.restore_session("offline-test-jwt-value")
	assert_true(bool(restored.get("ok", false)), "restore_session with token should report ok")
	assert_eq(restored.get("state", ""), "complete", "restore_session should set state to complete")
	assert_eq(_bg.export_session(), "offline-test-jwt-value", "export_session should return restored token")

	var cleared: Dictionary = _bg.restore_session("")
	assert_eq(cleared.get("state", ""), "idle", "restore_session('') should reset state to idle")
	assert_eq(_bg.export_session(), "", "export_session should be empty after clearing")

	var cancelled: Dictionary = _bg.cancel_login()
	assert_true(bool(cancelled.get("ok", false)), "cancel_login should succeed when idle")
	assert_eq(cancelled.get("state", ""), "cancelled", "cancel_login should report cancelled state")


func test_sdk_only_lobby_methods_return_library_not_loaded() -> void:
	if _bg.is_library_loaded():
		pass_test("Native redistributable is present; skipping absent-library lobby checks")
		return

	var calls: Array = [
		_bg.create_lobby("public"),
		_bg.join_lobby("lobby-123"),
		_bg.lobby_status("lobby-123"),
		_bg.fetch_ice("sess-123"),
		_bg.lobby_seat(),
		_bg.leave_lobby(),
	]
	for res in calls:
		assert_typeof(res, TYPE_DICTIONARY, "SDK call should return a Dictionary")
		assert_false(bool(res.get("ok", true)), "SDK call should fail when library is absent")
		assert_eq(res.get("code", ""), "library_not_loaded", "error code should be library_not_loaded")


func test_connect_fallback_methods_return_not_logged_on() -> void:
	if _bg.is_library_loaded():
		pass_test("Native redistributable is present; skipping offline connect fallback checks")
		return

	var calls: Array = [
		_bg.request_token("sapi"),
		_bg.logout(),
		_bg.bug_notices(),
		_bg.ack_bug_notices("[]"),
		_bg.ownership(),
		_bg.progress(),
		_bg.unlock_achievement("first_win"),
		_bg.set_stat("kills", 5),
		_bg.patch_notices(),
		_bg.ack_patch_notices("[]"),
		_bg.transfer_item("{}"),
		_bg.request_chat_token(),
		_bg.send_action("move", "{}"),
		_bg.start_game("{}"),
		_bg.set_ready(true),
		_bg.kick("peer-1"),
		_bg.send_chat("hello"),
		_bg.get_lobby_data("lobby-1"),
	]
	var report: Dictionary = _bg.report_bug("test bug", "0.1.0", "linux", "x86_64", "log text")
	var event: Dictionary = _bg.record_event("level_start")
	if _bg.has_method("set_consent"):
		assert_false(bool(report.get("ok", true)), "Unconfigured bug reports should fail")
		assert_eq(report.get("code", ""), "not_configured", "Reports require game and build configuration")
		assert_true(bool(event.get("ok", false)), "An event without consent should be a no-op")
		assert_false(bool(event.get("queued", true)), "An event without consent must not be queued")
		assert_eq(event.get("reason", ""), "consent_required", "Missing consent should be explicit")
	else:
		# Older versions use the signed-in API for both calls.
		calls.append_array([report, event])
	for res in calls:
		assert_typeof(res, TYPE_DICTIONARY, "connect fallback call should return a Dictionary")
		assert_false(bool(res.get("ok", true)), "connect fallback call should fail when logged out")
		assert_eq(res.get("code", ""), "not_logged_on", "connect fallback code should be not_logged_on")


func test_static_redact_masks_secrets() -> void:
	var raw := "token=supersecret123 ticket=my_ticket_abc Authorization: Bearer eyJhbGciOi.payload.sig safe=ok"
	var hidden: String = BlaziumGames.redact(raw)
	assert_does_not_have(hidden, "supersecret123", "redact should mask token= value")
	assert_does_not_have(hidden, "my_ticket_abc", "redact should mask ticket= value")
	assert_does_not_have(hidden, "eyJhbGciOi", "redact should mask Bearer token")
	assert_string_contains(hidden, "safe=ok", "redact should preserve non-secret text")
