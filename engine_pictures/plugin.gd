@tool
extends EditorPlugin
## Opens every scene of the project and saves pictures of the editor.


func _enter_tree() -> void:
	printerr("step plugin on")
	_run.call_deferred()
	_watch.call_deferred()


func _watch() -> void:
	for i in 10:
		await _wait(20.0)
		get_tree().root.get_texture().get_image().save_png(OS.get_environment("SHOTS").path_join("%s-watch-%d.png" % [OS.get_environment("SHOTS_NAME"), i]))
		printerr("step watch ", i)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _find(node: Node, type: String) -> Node:
	if node.get_class() == type:
		return node
	for child in node.get_children(true):
		var found := _find(child, type)
		if found:
			return found
	return null


func _press(key: Key, shift := false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.shift_pressed = shift
		event.pressed = down
		get_tree().root.push_input(event)


func _shoot(picture: String) -> void:
	await _wait(0.5)
	RenderingServer.force_draw()
	get_tree().root.get_texture().get_image().save_png(OS.get_environment("SHOTS").path_join(picture + ".png"))
	printerr("picture ", picture)


func _run() -> void:
	for i in 60:
		if not EditorInterface.get_resource_filesystem().is_scanning():
			break
		await _wait(0.5)
	printerr("step scanned")
	await _wait(4.0)
	for window in get_tree().root.find_children("*", "Window", true, false):
		if window.visible:
			printerr("window ", window.get_class(), " ", window.title)
			window.hide()
	var project: String = OS.get_environment("SHOTS_NAME")
	for scene in DirAccess.get_files_at("res://scenes"):
		if not scene.ends_with(".tscn"):
			continue
		EditorInterface.open_scene_from_path("res://scenes/" + scene)
		printerr("step opened ", scene)
		await _wait(2.5)
		var root := EditorInterface.get_edited_scene_root()
		var three := root is Node3D or not root.find_children("*", "VisualInstance3D", true, false).is_empty()
		EditorInterface.set_main_screen_editor("3D" if three else "2D")
		await _wait(1.0)
		var selection := EditorInterface.get_selection()
		selection.clear()
		for node in root.find_children("*", "GeometryInstance3D" if three else "CanvasItem", true, false):
			selection.add_node(node)
		await _wait(0.5)
		var editor := _find(EditorInterface.get_editor_main_screen(), "Node3DEditorViewport" if three else "CanvasItemEditorViewport")
		if editor:
			for child in editor.find_children("*", "Control", true, false) + [editor]:
				if child.focus_mode != Control.FOCUS_NONE and not child is BaseButton:
					child.grab_focus()
					break
		_press(KEY_F, not three)
		await _wait(1.0)
		if three and editor:
			var at: Vector2 = editor.get_global_rect().get_center()
			for i in 5:
				for down in [true, false]:
					var wheel := InputEventMouseButton.new()
					wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
					wheel.position = at
					wheel.global_position = at
					wheel.pressed = down
					get_tree().root.push_input(wheel)
			await _wait(1.5)
		printerr("step framed")
		selection.clear()
		var one: Node = root
		for part in root.find_children("*", "MeshInstance3D" if three else "Sprite2D", false):
			one = part
			break
		selection.add_node(one)
		EditorInterface.edit_node(one)
		await _wait(1.0)
		await _shoot("%s-%s" % [project, scene.get_basename()])
	EditorInterface.set_main_screen_editor("Script")
	for file in ["presenter.gd", "rules.gd"]:
		if FileAccess.file_exists("res://scripts/" + file):
			EditorInterface.edit_script(load("res://scripts/" + file), 20)
			await _wait(1.5)
			await _shoot("%s-script-%s" % [project, file.get_basename()])
	print("pictures done")
	get_tree().quit()
