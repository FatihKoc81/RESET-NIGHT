extends SceneTree
## Native display fallback captures the same actual main-menu 3D backdrop, not
## a mock or unrelated image. All original foreground UI controls stay live.
const OUTPOST:=preload("res://scripts/menu_outpost.gd")
func _initialize()->void:
	call_deferred("_capture")
func _capture()->void:
	var view:=SubViewport.new()
	view.size=Vector2i(1280,576)
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var city:=Node3D.new()
	city.set_script(OUTPOST)
	view.add_child(city)
	await process_frame
	assert(city.get("_camera")!=null)
	for i in range(12):
		await RenderingServer.frame_post_draw
	var img:=view.get_texture().get_image()
	assert(img!=null and img.get_width()==1280 and img.get_height()==576)
	var path:=OS.get_environment("RN_MENU_POSTER")
	assert(not path.is_empty())
	assert(img.save_png(path)==OK)
	print("REAL MENU POSTER CAPTURE PASS 1280x576")
	quit(0)
