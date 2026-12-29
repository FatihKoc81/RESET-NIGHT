extends SceneTree
## Verify the actual 3D source timeline independently + actual mobile video
## player path and skip/late audio replay behavior. Native gates measure time.
const Clock:=preload("res://scripts/purge_clock.gd")
const STREET:=preload("res://scripts/city_opening_3d.gd")
const REAL_MAP:=preload("res://scripts/gercek_harita.gd")
func _initialize()->void:
	call_deferred("_test")

func _wait_menu(intro:Node)->void:
	var deadline:=Time.get_ticks_msec()+45000
	while current_scene==intro and Time.get_ticks_msec()<deadline:
		await process_frame
	assert(current_scene!=intro and current_scene.scene_file_path.ends_with("MainMenu3D.tscn"))
	for i in range(5):await process_frame

func _test()->void:
	var view:=SubViewport.new()
	view.size=Vector2i(1280,576)
	view.own_world_3d=true
	root.add_child(view)
	var street:=Node3D.new()
	street.set_script(STREET)
	view.add_child(street)
	await process_frame
	assert(street.shops.size()==6 and street.people.size()==6 and street.vehicles.size()==2)
	street.seek(2.0)
	assert(street.phase=="LIFE" and street.shutter_count==0 and street.shops_lit==6 and street.street_people==6)
	var start_cam:Vector3=street.camera.position
	street.seek(5.0)
	assert(street.phase=="CLOSING" and street.shutter_count>0 and street.shutter_count<108)
	assert(street.camera.position.distance_to(start_cam)>2.0)
	street.seek(12.0)
	assert(street.phase=="NIGHT" and street.shutter_count==108 and street.street_people==0 and street.shops_lit==0)
	street.seek(18.3)
	assert(street.phase=="DAWN" and street.shutter_count<108 and street.shops_lit>0 and street.street_people>0)
	street.seek(20.2)
	assert(street.phase=="TITLE" and street.shutter_count==108 and street.street_people==0)
	view.queue_free()
	await process_frame
	# Exercise the exact menu-only staged map builder used on Android.
	var map:=REAL_MAP.new()
	root.add_child(map)
	await map.build_staged("karakol",.75,false)
	assert(map.find_children("*","MeshInstance3D",true,false).size()>0)
	map.queue_free()
	await process_frame
	var intro:Node=(load("res://scenes/ui/OpeningCinematic.tscn") as PackedScene).instantiate()
	root.add_child(intro)
	current_scene=intro
	await process_frame
	intro.set_process(false)
	var video:VideoStreamPlayer=intro.get("_video")
	assert(video.stream!=null and video.stream.resource_path=="res://assets/video/reset_night_city_19.ogv")
	assert(ResourceLoader.exists("res://assets/video/reset_night_city_19_phone.ogv"))
	var poster:=load("res://assets/ui/menu/home/phone_menu_actual.png") as Texture2D
	assert(poster!=null and poster.get_width()==1280 and poster.get_height()==576)
	assert(Engine.max_physics_steps_per_frame==32)
	assert(intro.get("_anons").stream.resource_path=="res://assets/audio/acilis_anonsu.wav")
	assert(intro.get("_anons").volume_db==0.0 and intro.get("_bed").volume_db==0.0)
	assert(intro.get("_bed").stream.resource_path=="res://assets/audio/intro_bed.ogg")
	assert(intro.get("_video_started"))
	intro.set("_time",1.2)
	intro.get("_skip").pressed.emit()
	await _wait_menu(intro)
	assert(not Engine.get_meta("rn_anons_heard",false))
	for i in range(190): await process_frame
	assert(not is_instance_valid(intro))
	current_scene.queue_free()
	await process_frame
	var late:Node=(load("res://scenes/ui/OpeningCinematic.tscn") as PackedScene).instantiate()
	root.add_child(late)
	current_scene=late
	await process_frame
	late.set_process(false)
	late.set("_time",20.7)
	late.set("_last_video_pos",20.7)
	late.get("_anons").stop() # Fixture of the completed exact announcement.
	late._finish("natural")
	await _wait_menu(late)
	assert(Engine.get_meta("rn_anons_heard",false))
	assert(current_scene.scene_file_path.ends_with("MainMenu3D.tscn"))
	for i in range(190):await process_frame
	assert(not is_instance_valid(late))
	current_scene.queue_free()
	await process_frame
	print("CITY OPENING RESULT failures=0: exact 3D timeline, real video stream, unchanged audio, actual skip and repeat menu handoffs")
	quit(0)
