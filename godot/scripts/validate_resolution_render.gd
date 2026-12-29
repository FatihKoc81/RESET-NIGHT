extends SceneTree
## Real Compatibility renderer test, fixed camera and unchanged 2D UI.
const Resolution:=preload("res://scripts/resolution_settings.gd")
func _initialize()->void:
	call_deferred("_run")
func _run()->void:
	var view:=SubViewport.new()
	view.size=Vector2i(1280,720)
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var env:=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color.BLACK
	view.add_child(env)
	var camera:=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=16.0
	camera.position=Vector3(0,0,8)
	view.add_child(camera)
	camera.make_current()
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color.WHITE
	# Thin geometric stripes demonstrate actual 3D raster resolution and
	# filtering, without sampling blurry textures or changing the camera.
	for i in range(260):
		var mesh:=MeshInstance3D.new()
		var box:=BoxMesh.new()
		box.size=Vector3(.012,12,0.04)
		mesh.mesh=box
		mesh.material_override=mat
		mesh.position.x=-14.0+float(i)*.11
		view.add_child(mesh)
	var canvas:=CanvasLayer.new()
	view.add_child(canvas)
	var panel:=ColorRect.new()
	panel.color=Color(0.03,0.09,0.12)
	panel.position=Vector2(0,0)
	panel.size=Vector2(1280,80)
	canvas.add_child(panel)
	var label:=Label.new()
	label.text="RESET NIGHT • UI FULL RESOLUTION 1280x720"
	label.position=Vector2(32,18)
	label.add_theme_font_size_override("font_size",32)
	canvas.add_child(label)
	var output:=OS.get_environment("RN_RESOLUTION_OUTPUT")
	assert(not output.is_empty())
	for preset in range(3):
		assert(Resolution.save(preset))
		Resolution.apply(view)
		for i in range(4): await RenderingServer.frame_post_draw
		var img:=view.get_texture().get_image()
		assert(img.get_width()==1280 and img.get_height()==720)
		assert(img.save_png(output+"/resolution-%d.png"%preset)==OK)
		print("REAL RENDER preset=%d scale=%.2f full=%s"%[preset,view.scaling_3d_scale,img.get_size()])
	print("REAL RESOLUTION RENDER COMPLETE")
	quit(0)
