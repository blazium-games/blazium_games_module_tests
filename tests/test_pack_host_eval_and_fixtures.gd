extends AutoworkTest

var _host: BlaziumGamesPackHost = null
var _temp_dirs: Array[String] = []


func _before_each() -> void:
	_host = BlaziumGamesPackHost.new()
	_host.set_kind("sapi")


func _after_each() -> void:
	for dir_path in _temp_dirs:
		_remove_dir_recursive(dir_path)
	_temp_dirs.clear()
	_host = null


func _make_temp_dir(tag: String) -> String:
	var base := OS.get_cache_dir().path_join("blazium_games_aw_%s_%d" % [tag, Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(base)
	_temp_dirs.append(base)
	return base


func _write_text(path: String, content: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(f, "should open temp file for writing: " + path)
	if f != null:
		f.store_string(content)
		f.close()


func _remove_dir_recursive(dir_path: String) -> void:
	if not DirAccess.dir_exists_absolute(dir_path):
		return
	var d := DirAccess.open(dir_path)
	if d == null:
		return
	d.list_dir_begin()
	var entry := d.get_next()
	while entry != "":
		if entry != "." and entry != "..":
			var full := dir_path.path_join(entry)
			if d.current_is_dir():
				_remove_dir_recursive(full)
			else:
				DirAccess.remove_absolute(full)
		entry = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(dir_path)


func test_eval_sandbox_and_failure_counting() -> void:
	var res: Dictionary = _host.eval("""
t.eq(1 + 1, 2)
t.ok(os == nil, "os stripped")
t.ok(debug == nil, "debug stripped")
t.ok(false, "intentional failure")
""")
	assert_true(bool(res.get("ok", false)), "script without runtime error should report ok=true")
	assert_eq(int(res.get("passed", 0)), 3, "should count 3 passing assertions")
	assert_eq(int(res.get("failed", 0)), 1, "should count 1 failing assertion")

	var runtime_err: Dictionary = _host.eval("error('boom')")
	assert_false(bool(runtime_err.get("ok", true)), "runtime error should report ok=false")
	assert_eq(runtime_err.get("error", ""), "runtime error", "runtime error should populate error field")


func test_set_pack_dir_and_require_source() -> void:
	assert_eq(_host.require_source("math_utils"), "", "require_source without pack_dir should return empty string")

	var sapi_dir := ProjectSettings.globalize_path("res://tests/fixtures/sapi_pack")
	_host.set_pack_dir(sapi_dir)

	var src: String = _host.require_source("math_utils")
	assert_string_contains(src, "function M.add", "require_source should read math_utils.luau")
	assert_eq(_host.require_source("missing_mod"), "", "require_source for missing file should return empty string")
	assert_eq(_host.require_source("../escape"), "", "require_source should reject '..' traversal")


func test_run_file_on_fixtures_and_missing_path() -> void:
	var sapi_test_path := ProjectSettings.globalize_path("res://tests/fixtures/sapi_pack/hello.test.luau")
	var sapi_res: Dictionary = _host.run_file(sapi_test_path, true)
	assert_true(bool(sapi_res.get("ok", false)), "sapi fixture run_file should succeed")
	assert_eq(int(sapi_res.get("failed", -1)), 0, "sapi fixture should have 0 failures")
	assert_gt(int(sapi_res.get("passed", 0)), 0, "sapi fixture should record passing assertions")
	assert_eq(sapi_res.get("path", ""), sapi_test_path, "run_file should echo path")
	assert_true(bool(sapi_res.get("test", false)), "run_file should echo test flag")

	var missing: Dictionary = _host.run_file(sapi_test_path + ".does_not_exist", true)
	assert_false(bool(missing.get("ok", true)), "missing file should return ok=false")
	assert_eq(missing.get("error", ""), "missing", "missing file should return error='missing'")


func test_run_tests_on_sapi_and_lobby_fixture_packs() -> void:
	var sapi_dir := ProjectSettings.globalize_path("res://tests/fixtures/sapi_pack")
	var sapi_summary: Dictionary = _host.run_tests(sapi_dir)
	var sapi_files: PackedStringArray = sapi_summary.get("files", PackedStringArray())
	assert_true(sapi_files.has("hello.test.luau"), "run_tests should discover hello.test.luau")
	assert_eq(int(sapi_summary.get("failed", -1)), 0, "sapi pack tests should have 0 failures")
	assert_gt(int(sapi_summary.get("passed", 0)), 0, "sapi pack tests should have passing assertions")

	_host.set_kind("lobby")
	var lobby_dir := ProjectSettings.globalize_path("res://tests/fixtures/lobby_pack")
	var lobby_summary: Dictionary = _host.run_tests(lobby_dir)
	var lobby_files: PackedStringArray = lobby_summary.get("files", PackedStringArray())
	assert_true(lobby_files.has("lobby.test.luau"), "run_tests should discover lobby.test.luau")
	assert_eq(int(lobby_summary.get("failed", -1)), 0, "lobby pack tests should have 0 failures")
	assert_gt(int(lobby_summary.get("passed", 0)), 0, "lobby pack tests should have passing assertions")


func test_validate_sapi_dir_valid_and_invalid() -> void:
	var valid_dir := ProjectSettings.globalize_path("res://tests/fixtures/sapi_pack")
	var valid_errs: PackedStringArray = _host.validate_sapi_dir(valid_dir)
	assert_eq(valid_errs.size(), 0, "valid sapi fixture dir should have no validation errors")

	var missing_errs: PackedStringArray = _host.validate_sapi_dir(valid_dir + "_missing_dir")
	assert_true(missing_errs.has("directory missing"), "missing dir should report directory missing")

	var bad_dir := _make_temp_dir("sapi_bad")
	_write_text(bad_dir.path_join("daily.luau"), "return {}\n")
	_write_text(bad_dir.path_join("items.luau"), "return {}\n")
	_write_text(bad_dir.path_join("BadName.luau"), "return {}\n")

	var errs: PackedStringArray = _host.validate_sapi_dir(bad_dir)
	assert_ge(errs.size(), 3, "should report feature id, capability id, and invalid logic name")
	var joined := "\n".join(errs)
	assert_string_contains(joined, "feature id", "daily.luau should be flagged as feature id")
	assert_string_contains(joined, "capability id", "items.luau should be flagged as capability id")
	assert_string_contains(joined, "not a logic name", "BadName.luau should be flagged as invalid logic name")


func test_validate_lobby_dir_valid_and_invalid() -> void:
	var valid_dir := ProjectSettings.globalize_path("res://tests/fixtures/lobby_pack")
	var valid_errs: PackedStringArray = _host.validate_lobby_dir(valid_dir)
	assert_eq(valid_errs.size(), 0, "valid lobby fixture dir should have no validation errors")

	var missing_errs: PackedStringArray = _host.validate_lobby_dir(valid_dir + "_missing_dir")
	assert_true(missing_errs.has("directory missing"), "missing lobby dir should report directory missing")

	var bad_dir := _make_temp_dir("lobby_bad")
	_write_text(bad_dir.path_join("notes.txt"), "not allowed\n")
	var pad := "0123456789abcdef".repeat(1100)
	_write_text(bad_dir.path_join("blazium.json"), "{\"uses\":[\"nope\"],\"pad\":\"" + pad + "\"}")

	var errs: PackedStringArray = _host.validate_lobby_dir(bad_dir)
	var joined := "\n".join(errs)
	assert_string_contains(joined, "not a lobby pack file", "unexpected file extension should be flagged")
	assert_string_contains(joined, "16 KiB", "oversized blazium.json should be flagged")
	assert_string_contains(joined, "unknown uses", "unknown uses entry should be flagged")
