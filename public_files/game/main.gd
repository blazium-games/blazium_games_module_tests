extends Node2D
# Started by desk.py, sessions.py or phone.py. T_MODE (on Android the property debug.t193.mode) says what to do.

const WORDS := {
	"CrashesDescription": "After a crash or a freeze, send the crash dump, cleaned log lines and details about your computer: language, window size and whether the window was in front, processor, graphics card and driver. Also report when the game did not close properly.",
	"ErrorsDescription": "Send script error reports with the recent scene. They can include the same details about your computer.",
}
var analytics: Object = Engine.get_singleton("Analytics")
var games: Object = Engine.get_singleton("BlaziumGames")
var phone := OS.get_name() == "Android"
var look := 0

func say(text: String) -> void:
	print("T193 ", text)

func check(good: bool, text: String, more: Variant = "") -> void:
	say(("PASS " if good else "FAIL ") + text + ("" if good else " (%s)" % [more]))

func frames(count := 5) -> void:
	for i in count:
		await get_tree().process_frame

func shot(title: String) -> void:
	await frames()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("T_SHOTS").path_join(title + ".png"))

func tap(at: Vector2) -> void:
	# A finger. The engine makes the click out of it, as on a phone.
	for down in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.index = 0
		touch.position = at
		touch.pressed = down
		Input.parse_input_event(touch)
		await frames(3)

func wheel(at: Vector2) -> void:
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_WHEEL_DOWN
		click.pressed = down
		click.position = at
		click.global_position = at
		Input.parse_input_event(click)
	await frames(2)

func reach(box: Control, target: Control) -> bool:
	for i in 60:
		if box.get_global_rect().grow(1).encloses(target.get_global_rect()):
			return true
		await wheel(box.get_global_rect().get_center())
	return false

func type(text: String) -> void:
	for letter in text:
		for down in [true, false]:
			var key := InputEventKey.new()
			key.unicode = letter.unicode_at(0) if down else 0
			key.keycode = letter.to_upper().unicode_at(0) as Key
			key.pressed = down
			Input.parse_input_event(key)
		await frames(1)

func _draw() -> void:
	# Something to see in the picture of the report.
	var size := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, size), Color("1d3b53"))
	for i in 7:
		draw_circle(Vector2(size.x * (0.1 + 0.13 * i), size.y * (0.25 + 0.08 * (i % 4))), 26, Color.from_hsv(i / 7.0, 0.7, 0.95))
	draw_rect(Rect2(0, size.y * 0.72, size.x, size.y * 0.28), Color("3f7d4e"))

func _ready() -> void:
	var mode := OS.get_environment("T_MODE")
	if phone:
		var out := []
		OS.execute("getprop", ["debug.t193.mode"], out)
		mode = "".join(out).strip_edges()
	say("started %s, engine %s, %s" % [mode, Engine.get_version_info().get("external_string", Engine.get_version_info().string), RenderingServer.get_video_adapter_name()])
	await frames(10)
	if mode in ["consent", "form"]:
		var address := IP.resolve_hostname("api.blazium.online")
		if not address in ["127.0.0.1", "10.0.2.2"]:
			say("STOP the address is " + address)
			get_tree().quit(3)
			return
	match mode:
		"consent": await consent()
		"form": await form()
		"look": await own_look()
		"library": await library()
		"placed": await placed()
		"sessions": await sessions()
	say("ended")
	get_tree().quit()

func consent() -> void:
	var window: Control = ClassDB.instantiate("TelemetryConsentDialog")
	window.hide()
	# In a layer of its own it gets the size of the screen. Right under a Node2D it would have none.
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(window)
	window.open_dialog()
	await frames(15)
	var room := get_viewport_rect()
	var place := "at %d x %d" % [room.size.x, room.size.y]
	var panel: Control = window.find_child("Panel", true, false)
	for part: String in WORDS:
		var label: Label = window.find_child(part, true, false)
		check(label.text == WORDS[part], "%s shows the new words %s" % [part, place], label.text)
	check(room.encloses(panel.get_global_rect()), "the window is inside the screen " + place, panel.get_global_rect())
	check(window.size == room.size and absf(panel.get_global_rect().get_center().x - room.get_center().x) <= 1, "the window is in the middle, and the game behind it is dark " + place, [window.size, panel.get_global_rect()])
	var wide := []
	var cut := []
	for control: Control in window.find_children("*", "Control", true, false):
		if not control.is_visible_in_tree() or not (control is Label or control is BaseButton):
			continue
		var rect := control.get_global_rect()
		if rect.position.x < panel.get_global_rect().position.x or rect.end.x > panel.get_global_rect().end.x:
			wide.append(control.name)
		if control is Label and control.size.y + 1 < control.get_minimum_size().y:
			cut.append(control.name)
	check(wide.is_empty() and cut.is_empty(), "no text and no button is cut off at the side " + place, [wide, cut])
	if phone:
		await follow(window, func(): return not window.is_visible_in_tree())
		say("answers %s" % analytics.get_telemetry_consent())
		return
	await shot("consent-%d-1" % room.size.x)
	var boxes: Array = [window.find_child("ChoicesScroll", true, false), window.find_child("WindowScroll", true, false)]
	var usage: Control = window.find_child("UsageDescription", true, false)
	var seen := await reach(boxes[0], usage) if boxes[0].vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED else await reach(boxes[1], usage)
	check(seen, "the last text can be scrolled into view " + place, usage.get_global_rect())
	await shot("consent-%d-2" % room.size.x)
	var accept: Control = window.find_child("AcceptAllButton", true, false)
	await reach(boxes[1], accept)
	check(room.encloses(accept.get_global_rect()), "Accept all can be reached " + place, accept.get_global_rect())
	await shot("consent-%d-3" % room.size.x)
	await tap(accept.get_global_rect().get_center())
	check(not window.is_visible_in_tree() and analytics.get_telemetry_consent().get("crashes") == "accepted", "a tap on Accept all closes the window and saves the answers " + place, analytics.get_telemetry_consent())

# On a phone somebody else taps. This tells where things are.
func follow(node: Node, over: Callable) -> void:
	var end := Time.get_ticks_msec() + 240000
	while not over.call() and Time.get_ticks_msec() < end:
		var where := {}
		for control: Control in node.find_children("*", "Control", true, false):
			if control.is_visible_in_tree() and not String(control.name).begins_with("@"):
				var rect := control.get_global_rect()
				where[control.name] = [int(rect.position.x), int(rect.position.y), int(rect.size.x), int(rect.size.y)]
				if control is BaseButton and control.toggle_mode:
					where[control.name].append(control.button_pressed)
				if control is TextEdit:
					where[control.name].append(control.text)
				if control is Label:
					where[control.name].append(control.text)
		where["screen"] = [int(get_viewport_rect().size.x), int(get_viewport_rect().size.y)]
		where["keyboard"] = [DisplayServer.virtual_keyboard_get_height()]
		# Android cuts a long line of the log, so each thing has its own.
		look += 1
		for what: String in where:
			say("WHERE %d %s" % [look, JSON.stringify({what: where[what]})])
		say("LOOKED %d" % look)
		await get_tree().create_timer(0.7, true).timeout

func form() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var made: CanvasLayer = ClassDB.instantiate("BlaziumBugReportForm")
	add_child(made)
	var results := []
	made.finished.connect(func(result): results.append(result))
	for round in 2:
		made.open("Level 3" if round == 0 else "")
		await frames(15)
		var root: Control = made.get_child(0, true)
		var place := "at %d x %d" % [get_viewport_rect().size.x, get_viewport_rect().size.y]
		var panel: Control = root.find_child("Panel", true, false)
		if round == 0:
			check(get_tree().paused, "the game is paused while the form is open")
			check(root.find_child("Preview", true, false) != null, "the form shows a picture of the game")
			check(not root.find_child("SendPicture", true, false).button_pressed and not root.find_child("SendDetails", true, false).button_pressed, "picture and details are off at first")
			check(get_viewport_rect().encloses(panel.get_global_rect()), "the form is inside the screen " + place, panel.get_global_rect())
		if phone:
			await follow(root, func(): return not made.is_open())
		else:
			await shot("form-%d-1" % get_viewport_rect().size.x) if round == 0 else null
			var fields: Control = root.find_child("Fields", true, false)
			await tap(root.find_child("Message", true, false).get_global_rect().get_center())
			await type("The door is stuck" if round == 0 else "Second report")
			if round == 0:
				for part in ["SendPicture", "SendDetails"]:
					var tick: Control = root.find_child(part, true, false)
					check(await reach(fields, tick), "%s can be scrolled into view %s" % [part, place], tick.get_global_rect())
					await tap(tick.get_global_rect().get_center())
					check(tick.button_pressed, "a tap ticks " + part)
				await shot("form-%d-2" % get_viewport_rect().size.x)
			await tap(root.find_child("Send", true, false).get_global_rect().get_center())
			for i in 600:
				if results.size() > round:
					break
				await frames(1)
			await frames()
			var told: String = root.find_child("Status", true, false).text
			check(told == "Thank you. The report was sent.", "the form says that the report was sent", [told, results])
			if round == 0:
				await shot("form-%d-3" % get_viewport_rect().size.x)
			await tap(root.find_child("Cancel", true, false).get_global_rect().get_center())
			await frames()
		check(not made.is_open() and not get_tree().paused, "a tap on Close closes the form, and the game goes on")
		say("result %s" % [results])

func own_look() -> void:
	# The form with the words and the colors of the game.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var words := Translation.new()
	words.locale = "de"
	for pair in [["Report a bug", "Fehler melden"], ["What happened, and what did you expect?", "Was ist passiert, und was hast du erwartet?"], ["Send this picture", "Dieses Bild senden"], ["Send", "Senden"], ["Cancel", "Abbrechen"]]:
		words.add_message(pair[0], pair[1])
	TranslationServer.add_translation(words)
	TranslationServer.set_locale("de")
	var look_theme := Theme.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("5b2a86")
	look_theme.set_stylebox("panel", "PanelContainer", box)
	look_theme.set_color("font_color", "Label", Color("ffd700"))
	var made: CanvasLayer = ClassDB.instantiate("BlaziumBugReportForm")
	made.form_theme = look_theme
	add_child(made)
	made.open("")
	await frames(15)
	var root: Control = made.get_child(0, true)
	var title: Label = root.find_child("Title", true, false)
	check(title.atr(title.text) == "Fehler melden", "the form takes the translation of the game", title.atr(title.text))
	await shot("look-%d" % get_viewport_rect().size.x)
	var corner: Vector2 = root.find_child("Panel", true, false).get_global_rect().position + Vector2(8, 8)
	var seen := get_viewport().get_texture().get_image().get_pixelv(Vector2i(corner))
	check(absf(seen.r - box.bg_color.r) + absf(seen.g - box.bg_color.g) + absf(seen.b - box.bg_color.b) < 0.05, "the form has the color of the game's theme", seen)

func library() -> void:
	var image := get_viewport().get_texture().get_image()
	image.save_png("user://shot.png")
	var told := []
	games.bug_report_finished.connect(func(result): told.append(result))
	say("init " + games.init())
	var first: Dictionary = games.report_bug("Picture test", "1.0", "", "", "", "", "user://shot.png")
	await frames(10)
	say("LIBRARY " + JSON.stringify({"folder": OS.get_user_data_dir(), "answer": first, "signal": told}))
	games.shutdown()

func sessions() -> void:
	var c := OS.get_environment("T_CASE")
	var window: Control = ClassDB.instantiate("TelemetryConsentDialog")
	window.hide()
	add_child(window)
	analytics.track("mark_before", {"mark": c + "-before"})
	await get_tree().create_timer(3.0).timeout
	if c == "code":
		analytics.set_telemetry_consent({"crashes": true, "errors": true, "performance": true, "usage": true})
	elif c != "quiet":
		window.open_dialog()
		await frames(10)
		var off: String = {"no_usage": "UsageToggle", "no_performance": "PerformanceToggle"}.get(c, "")
		if off != "":
			for toggle in window.find_children("*Toggle", "BaseButton", true, false):
				toggle.button_pressed = toggle.name != off
		await tap(window.find_child("AcceptAllButton" if off == "" else "SaveButton", true, false).get_global_rect().get_center())
		say("window closed %s, answers %s" % [not window.is_visible_in_tree(), analytics.get_telemetry_consent()])
	analytics.track("mark_after", {"mark": c + "-after"})
	await get_tree().create_timer(float(OS.get_environment("T_SEC"))).timeout
	say("SESSION " + String(analytics.get_resolved_config().get("session_id", "")))

func placed() -> void:
	# The examples of the docs, directly under this Node2D. T_CASE says which one.
	var c := OS.get_environment("T_CASE")
	var Analytics := analytics
	var window: Control = ClassDB.instantiate("TelemetryConsentDialog")
	if c in ["camera_before", "camera_layer", "camera_view"]:
		var camera := Camera2D.new()
		camera.position = Vector2(900, 500)
		camera.zoom = Vector2(1.5, 1.5)
		add_child(camera)
	if c in ["layer", "camera_layer", "answered_layer"]:
		var layer := CanvasLayer.new()
		layer.layer = 100
		add_child(layer)
		window.hide()
		layer.add_child(window)
	elif c == "answered_before":
		add_child(window)
	else:
		window.hide()
		if c in ["view", "camera_view"]:
			window.top_level = true # What the engine does in blazium 1106 and 1107.
		add_child(window)
	if c.begins_with("answered"):
		if not Analytics.has_consent_choice():
			analytics.set_telemetry_consent({"crashes": true, "errors": true, "performance": true, "usage": true})
		say("PLACED %s has an answer %s, window on the screen %s" % [c, Analytics.has_consent_choice(), window.is_visible_in_tree()])
		return
	if not Analytics.has_consent_choice() or window.is_answer_outdated():
		window.open_dialog()
	await frames(15)
	if c in ["view", "camera_view"]:
		var view := get_viewport().get_canvas_transform().affine_inverse()
		window.rotation = view.get_rotation()
		window.scale = view.get_scale()
		window.position = view.origin
		await frames(5)
	var seen: Rect2 = window.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, window.size)
	say("PLACED %s covers %s of %s" % [c, seen, get_viewport_rect().size])
	await shot("placed-" + c)
