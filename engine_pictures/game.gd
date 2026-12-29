extends Node


func _ready() -> void:
	for i in 3:
		await get_tree().create_timer(3.0).timeout
		await RenderingServer.frame_post_draw
		var picture := "%s-game-%s-%d.png" % [OS.get_environment("SHOTS_NAME"), OS.get_environment("SHOTS_SCENE"), i]
		get_tree().root.get_texture().get_image().save_png(OS.get_environment("SHOTS").path_join(picture))
	print("game done")
	get_tree().quit()
