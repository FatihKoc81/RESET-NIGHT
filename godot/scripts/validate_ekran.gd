extends SceneTree
## Bütün ekranları telefon genişliğinde (2400x1080 = 1600x720 tuval) dolaşır:
## taşan ya da kesilen yazı, ekranın dışında kalan düğme ve sade (plakasız) düğme arar.
## Kullanım: godot --headless --script res://scripts/validate_ekran.gd

const UI := preload("res://scripts/arayuz.gd")

var failures: Array[String] = []
var looked := 0

func _initialize() -> void:
	call_deferred("_run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func _run() -> void:
	root.size = Vector2i(1920, 1080) if OS.get_environment("RN_TV") == "1" else Vector2i(2400, 1080)
	var records := ConfigFile.new()
	records.set_value("years", "open", 10)
	records.save("user://records.cfg")
	change_scene_to_file("res://scenes/ui/MainMenu3D.tscn")
	await scene_changed
	await frames(12)
	var profile := root.get_node("PlayerProfile")
	profile.stats = {"kills": 128450, "crates": 1140, "waves": 2600, "games": 912, "wins": 311, "win_defense": 1}
	profile.xp = 320
	profile.level = 48
	profile.credits = 1284500
	print("TUVAL ", root.get_visible_rect().size)
	await _look("ana")
	for page in ["weapons", "equipment", "character", "garage", "profile", "market", "messages", "settings", "missions", "achievements", "ranking", "event", "rewards", "coop"]:
		current_scene._on_home_action(page)
		await _look(page)
	current_scene._show_controls()
	await _look("Nişan ve hareket")
	current_scene._show_editor()
	await _look("Tuş düzeni")
	current_scene._touch_editor._next()
	await _look("Dört parmak")
	for gun in ["durbunlu", "tufek", "makineli", "kalas", "standard", "breach", "pistol", "bat"]:
		current_scene._show_weapons(gun)
		await _look("silah " + gun)
	for tab in ["silah", "kiyafet", "gelistir", "takas"]:
		current_scene._show_market(tab)
		await _look("market " + tab)
	current_scene._show_credits()
	await _look("emeği geçenler")
	current_scene._show_home()
	await frames(2)
	current_scene._on_home_action("story")
	await _look("yıllar")
	for c in range(1, 21):
		current_scene._choose_chapter(c, "story")
		await _look("brifing %d" % c)
	await _match()
	for f in failures:
		print("TAŞMA ", f)
	print("EKRAN %s: %d ekran, %d sorun" % ["OK" if failures.is_empty() else "FAIL", looked, failures.size()])
	paused = false
	current_scene.queue_free()
	await frames(5)
	quit(0 if failures.is_empty() else 1)

func _match() -> void:
	root.get_node("NetworkManager").chapter = 3
	Engine.set_meta("rn_anons_heard", true)
	change_scene_to_file("res://scenes/Main3D.tscn")
	await scene_changed
	await frames(10)
	var d := get_first_node_in_group("director")
	d.skip_intro()
	var hud := get_first_node_in_group("hud")
	var bag := (get_first_node_in_group("player") as Node).get_node("InventoryManager")
	for item in [["cloth", 3], ["alcohol", 2], ["scrap_metal", 1], ["wood_plank", 6], ["molotov", 2]]:
		bag.add_item(item[0], item[1])
	await _look("oyun")
	hud.toggle_inventory()
	await _look("çanta")
	hud.toggle_inventory()
	hud.toggle_pause()
	await _look("duraklatma")
	hud._open_store()
	await _look("cephanelik")
	hud._close_store()
	hud.toggle_pause()
	d.lifeline.unpack([2,45.0,1.0,0,0,0], true)
	d.kills = 412
	d.score = 128450
	d._end(true)
	await frames(10)
	await _look("sonuç")

func _look(name: String) -> void:
	await frames(5)
	looked += 1
	var view := root.get_visible_rect()
	for node in root.find_children("*", "Control", true, false):
		var c := node as Control
		if not c.is_visible_in_tree() or c.modulate.a < 0.05 or c.is_queued_for_deletion():
			continue
		var words := ""
		if c is Label:
			words = (c as Label).text
		elif c is Button:
			words = (c as Button).text
			# Resimli düğmenin ekran okuyucu yazısı görünmez.
			if c.get_theme_color("font_color").a < 0.05:
				words = ""
		if c is Button and (c as Button).get_theme_stylebox("normal") is StyleBoxFlat and not (c as Button).flat:
			_bad(name, c, words, "sade düğme")
		if words.strip_edges() == "":
			continue
		var box := c.get_global_rect()
		# Kaydırılan listenin görünmeyen satırı sayılmaz; yandan taşma yine sayılır.
		var clip := view
		var scroll := false
		var up := c.get_parent()
		while up is Control:
			if up is ScrollContainer:
				clip = clip.intersection((up as Control).get_global_rect())
				scroll = true
			up = up.get_parent()
		if scroll and not clip.grow(-2.0).intersects(box):
			continue
		if not scroll and not view.grow(1.5).encloses(box):
			_bad(name, c, words, "ekran dışında %s" % box)
		# Kabın dışına çıkan yazı.
		up = c.get_parent()
		while up is Control and not up is ScrollContainer:
			if up is PanelContainer or up is Button:
				if not (up as Control).get_global_rect().grow(2.0).encloses(box):
					_bad(name, c, words, "kabından taşıyor %s / %s" % [box, (up as Control).get_global_rect()])
				break
			up = up.get_parent()
		# Yazının kendisi kutusuna sığıyor mu?
		if c is Label:
			var label := c as Label
			var font := label.get_theme_font("font")
			var px := label.get_theme_font_size("font_size")
			if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
				for part in words.split("\n"):
					var wide := font.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
					if wide > label.size.x + 2.0:
						_bad(name, c, part, "kesik: %d > %d" % [wide, label.size.x])
			elif label.get_visible_line_count() < label.get_line_count() or label.get_line_count() * label.get_line_height() > label.size.y + 6.0:
				_bad(name, c, words, "satırı sığmıyor: %d satır, boy %d" % [label.get_line_count(), label.size.y])
		elif c is Button:
			var b := c as Button
			var wide := b.get_theme_font("font").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
			if wide > b.size.x - 6.0:
				_bad(name, c, words, "düğmeye sığmıyor: %d > %d" % [wide, b.size.x])

func _bad(page: String, c: Control, words: String, why: String) -> void:
	var text := "%s | %s | %s | %s" % [page, words.left(50).replace("\n", " "), why, c.get_class()]
	if not failures.has(text):
		failures.append(text)
