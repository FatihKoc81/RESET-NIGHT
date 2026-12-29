extends SceneTree
## Actual live intro screenshots; run only under display-capable Godot.
func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	var intro := (load("res://scenes/ui/OpeningCinematic.tscn") as PackedScene).instantiate()
	root.add_child(intro)
	current_scene=intro
	await process_frame
	intro.set_process(false)
	for frame in [["01-open-shops",1.9],["02-shutter-closing",5.3],["03-empty-night",12.5],["04-dawn-return",18.4],["05-title",20.0]]:
		intro._set_timeline(float(frame[1]))
		await process_frame
		await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		assert(image.get_width()>500)
		assert(image.save_png("user://%s.png" % frame[0])==OK)
		print("CITY OPENING SCREENSHOT ",frame[0])
	quit(0)
