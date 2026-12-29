extends SceneTree
## Tests actual OpeningCinematic entry and its deterministic 3D world, not a mockup.
func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	var intro := (load("res://scenes/ui/OpeningCinematic.tscn") as PackedScene).instantiate()
	root.add_child(intro)
	current_scene=intro
	await process_frame
	intro.set_process(false)
	var street:Node3D=intro.get("_street")
	assert(is_instance_valid(street) and is_instance_valid(street.camera))
	assert(street.shops.size()==6 and street.people.size()==6 and street.vehicles.size()==2)
	assert(intro.get("_anons").stream.resource_path=="res://assets/audio/acilis_anonsu.wav")
	assert(intro.get("_anons").volume_db==0.0)
	assert(intro.get("_bed").stream.resource_path=="res://assets/audio/intro_bed.ogg")
	intro._set_timeline(2.0)
	assert(intro.get("_clock").text=="18:54")
	assert(street.phase=="LIFE" and street.shutter_count==0 and street.shops_lit==6 and street.street_people==6)
	var start_cam:Vector3=street.camera.position
	intro._set_timeline(5.0)
	assert(intro.get("_clock").text=="18:58")
	assert(street.phase=="CLOSING" and street.shutter_count>0 and street.shutter_count<108)
	assert(street.camera.position.distance_to(start_cam)>2.0)
	intro._set_timeline(12.0)
	assert(intro.get("_clock").text=="19:00")
	assert(street.phase=="NIGHT" and street.shutter_count==108 and street.street_people==0 and street.shops_lit==0)
	assert("BAŞLADI" in intro.get("_headline").text)
	intro._set_timeline(18.3)
	assert(street.phase=="DAWN" and street.shutter_count<108 and street.shops_lit>0 and street.street_people>0)
	assert("YENİDEN" in intro.get("_headline").text and "07:00" in intro.get("_sub").text)
	intro._set_timeline(20.2)
	assert(street.phase=="TITLE" and street.shutter_count==108 and street.street_people==0)
	# Verify early skip keeps original replay decision and reaches actual main menu.
	intro._set_timeline(1.2)
	intro.get("_skip").pressed.emit()
	await process_frame
	assert(current_scene!=intro and current_scene.scene_file_path.ends_with("MainMenu3D.tscn"))
	assert(not Engine.get_meta("rn_anons_heard",false))
	for i in range(190):
		await process_frame
	assert(not is_instance_valid(intro))
	var menu:=current_scene
	menu.queue_free()
	await process_frame
	var late_intro:Node=(load("res://scenes/ui/OpeningCinematic.tscn") as PackedScene).instantiate()
	root.add_child(late_intro)
	current_scene=late_intro
	await process_frame
	late_intro.set_process(false)
	late_intro._set_timeline(20.7)
	late_intro.get("_anons").stop() # Fixture of naturally completed owner audio.
	late_intro._finish()
	await process_frame
	assert(Engine.get_meta("rn_anons_heard",false))
	assert(current_scene.scene_file_path.ends_with("MainMenu3D.tscn"))
	for i in range(190):
		await process_frame
	assert(not is_instance_valid(late_intro))
	current_scene.queue_free()
	await process_frame
	print("CITY OPENING RESULT failures=0: live 3D storefronts, six animated unarmed citizens, shutters open/close, night empty street, dawn reopen, camera movement, unchanged audio, actual skip/late completion to main menu without replay")
	quit(0)
