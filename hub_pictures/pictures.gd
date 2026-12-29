extends Node
## Pictures of the Hub's notice about new terms: demo data, several window sizes, the open step and the answer after it.

const SIZES := [Vector2i(800, 520), Vector2i(1100, 720), Vector2i(1920, 1080)]
const OUT := "user://pictures"
var _failed := 0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	_run.call_deferred()


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _check(ok: bool, what: String) -> void:
	print("%s: %s" % ["ok" if ok else "FAILED", what])
	if not ok:
		_failed += 1


func _shot(file: String) -> void:
	await _wait(0.6)
	get_viewport().get_texture().get_image().save_png(OUT.path_join(file + ".png"))


func _inside(c: Control) -> bool:
	return get_viewport().get_visible_rect().grow(0.5).encloses(c.get_global_rect())


func _run() -> void:
	await _wait(6.0)
	var main: Node = get_tree().current_scene
	if main.get("_dashboard_view") == null:
		main = main.find_child("*", true, false)
	var dash: Node = main._dashboard_view
	var sess := get_node("/root/HubSession")
	if OS.get_environment("HUB_STEP_SERVICE") == "1":
		await _service(main, dash, sess)
		get_tree().quit(1 if _failed > 0 else 0)
		return
	for size in SIZES:
		DisplayServer.window_set_size(size)
		var tag := "%dx%d" % [size.x, size.y]
		sess.clear_session(false)
		main.select_page(main.Page.DASHBOARD)
		await _wait(0.5)
		sess.handle_ws_message('{"action":"login_pending","gate":"legal_required"}')
		await _shot(tag + "_sign_in_waits")
		sess.cancel_login()
		sess.start_login()
		await _wait(4.0)
		_check(dash.is_signed_in(), tag + " signed in to the demo")
		_check(not dash._step_row.visible, tag + " no notice while nothing is open")
		sess.note_account_step("/private/games", 403, {"error": {"code": 4110}})
		for s in dash.SECTIONS:
			dash._select_section(int(s[0]))
			await _wait(0.4)
			_check(dash._step_row.is_visible_in_tree(), "%s %s shows the notice" % [tag, s[1]])
			_check(_inside(dash._step_row), "%s %s keeps the notice inside the window" % [tag, s[1]])
			for b in dash._step_row.find_children("*", "Button", true, false):
				_check(_inside(b), "%s %s keeps '%s' inside the window" % [tag, s[1], b.text])
			await _shot("%s_%s" % [tag, str(s[1]).to_lower().replace(" ", "_")])
		dash._select_section(0)
		for code in [4111, 4112]:
			sess.note_account_step("/private/games", 403, {"error": {"code": code}})
			await _shot("%s_step_%d" % [tag, code])
	print("pictures: %s, failed: %d" % [ProjectSettings.globalize_path(OUT), _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _button(dash: Node, text: String) -> Button:
	for b in dash._step_row.find_children("*", "Button", true, false):
		if b.text == text:
			return b
	return null


## The real requests, answered by the stand-in service.
func _service(main: Node, dash: Node, sess: Node) -> void:
	var accepted := OS.get_environment("HUB_STEP_FILE")
	DisplayServer.window_set_size(Vector2i(1100, 720))
	for way in ["check again", "back from the browser"]:
		DirAccess.remove_absolute(accepted)
		sess._jwt = "not-a-real-token"
		sess.profile = {"display_name": "Test Person", "username": "test"}
		sess.authenticated.emit(sess.profile)
		main.select_page(main.Page.DASHBOARD)
		dash.reload()
		await _wait(2.0)
		_check(dash._step_row.is_visible_in_tree(), way + ": a refused answer shows the notice")
		_check(dash.is_signed_in(), way + ": the person stays signed in")
		await _shot("service_open_" + way.replace(" ", "_"))
		_button(dash, "Check again").pressed.emit()
		await _wait(1.5)
		_check(dash._step_row.visible, way + ": the notice stays while the terms are still open")
		await _wait(4.0)
		FileAccess.open(accepted, FileAccess.WRITE).store_string("yes")
		if way == "check again":
			_button(dash, "Check again").pressed.emit()
		else:
			sess.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
		await _wait(3.0)
		_check(not dash._step_row.visible, way + ": the notice goes away after the terms are accepted")
		_check(dash._game_option.item_count == 1, way + ": the games load by themselves afterwards")
		await _shot("service_done_" + way.replace(" ", "_"))
		sess.clear_session(false)
		_check(sess.account_step.is_empty(), way + ": signing out clears the step")
		await _wait(0.5)
