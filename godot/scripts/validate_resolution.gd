extends SceneTree
const Resolution:=preload("res://scripts/resolution_settings.gd")
var failures:=0
var static_phone:=OS.get_environment("RN_FORCE_PHONE_MENU")=="1"
func _initialize()->void:
	call_deferred("_run")
func check(ok:bool,label:String)->void:
	if ok: print("PASS RESOLUTION "+label)
	else:
		failures+=1
		push_error("FAIL RESOLUTION "+label)
func frames(n:int)->void:
	for i in range(n): await process_frame
func _run()->void:
	check(Resolution.selected()==0 and is_equal_approx(Resolution.scale(),.6),"fresh install Low 60%")
	change_scene_to_file("res://scenes/ui/MainMenu3D.tscn")
	await scene_changed
	await frames(8)
	var menu:=current_scene
	if static_phone:
		var poster:=menu.find_child("ActualPhoneOutpost",true,false) as TextureRect
		check(poster!=null and poster.texture!=null and poster.texture.get_width()==1280 and poster.texture.get_height()==576,"phone actual 3D scene poster loaded")
		check(menu._world_view==null and menu.find_child("OutpostWorld",true,false)==null,"no live heavy 3D menu viewport or scene on phone")
	else:
		check(is_equal_approx(menu._world_view.scaling_3d_scale,.6),"actual home 3D viewport Low")
	menu.find_child("settings",true,false).pressed.emit()
	await frames(3)
	for i in range(3):
		var b:=menu.find_child("resolutionQuality%d"%i,true,false) as Button
		check(b!=null,"visible settings option %d"%i)
		if b!=null: b.pressed.emit()
		await frames(2)
		var label:=menu.find_child("resolutionSelection",true,false) as Label
		check(label.text=="Seçili: "+Resolution.NAMES[i],"confirmed UI selection %d"%i)
		if static_phone:
			check(Resolution.selected()==i and menu._world_view==null,"phone valid stored preference, no active background viewport %d"%i)
		else:
			check(Resolution.selected()==i and is_equal_approx(menu._world_view.scaling_3d_scale,Resolution.SCALES[i]),"actual live viewport and saved preference %d"%i)
	menu.find_child("pageBack",true,false).pressed.emit()
	await frames(3)
	menu.find_child("settings",true,false).pressed.emit()
	await frames(3)
	check(Resolution.selected()==2 and menu.find_child("resolutionSelection",true,false).text=="Seçili: "+Resolution.NAMES[2],"saved High preserved on reopen")
	menu.find_child("resolutionQuality0",true,false).pressed.emit()
	await frames(2)
	menu.find_child("pageBack",true,false).pressed.emit()
	await frames(3)
	menu.find_child("start",true,false).pressed.emit()
	await frames(4)
	menu._focus.pressed.emit()
	await scene_changed
	await frames(12)
	var director:=get_first_node_in_group("director")
	check(director!=null and is_equal_approx(root.scaling_3d_scale,.60),"actual solo game starts at selected 60%")
	var ui_size:=root.get_visible_rect().size
	check(ui_size.x>0 and ui_size.y>0,"full-size UI viewport unchanged")
	print("RESOLUTION RESULT failures=%d"%failures)
	quit(0 if failures==0 else 1)
