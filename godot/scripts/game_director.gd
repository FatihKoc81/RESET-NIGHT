extends Node

const PerformanceTuning:= preload("res://scripts/performance_tuning.gd")
const HUMAN_MODEL_SCRIPT:= preload("res://scripts/human_model.gd")
const ENEMY_SCRIPT:= preload("res://scripts/enemy.gd")
const FONTS:= preload("res://scripts/ui_fonts.gd")


const NIGHT_LENGTH:= 420.0
const SUPPLY_CACHE_GOAL:= 3
const SUPPLY_CACHE_REWARD:= 750
const SAVE_PATH:= "user://save_game.dat"
const RECORD_PATH:= "user://records.cfg"
const MENU_SCENE:= "res://scenes/ui/MainMenu3D.tscn"

const EFEKT := preload("res://scripts/efekt.gd")
const Harbor := preload("res://scripts/harbor.gd")
const Years := preload("res://scripts/purge_years.gd")
## Oynanan yılın bütün kuralları (purge_years.gd). Bölüm = bir yılın 20 Temmuz gecesi.
var plan := Years.plan(1)
var harbor := false
## Karakol'da dalga öncesi görevler: hangi dalgadan önce bitirildiyse o bit açılır.
var task_mask := 0
var _mask_seen := 0
var _fed := 0
var rushes := 0
var _warned := {}
var _next_button: Button
const KIND_NAMES := {"runner": "Koşucu", "brute": "İri kıyım", "gunner": "Silahlı", "shield": "Kalkanlı", "thrower": "Molotofçu", "sniper": "Keskin nişancı"}
const TASKS := {
	"generator": {"pos": Vector3(0, 0, -15.6), "seconds": 7.0, "text": "Jeneratörü çalıştır", "phase": "JENERATÖRÜ ÇALIŞTIR"},
	"wounded": {"pos": Vector3(14, 0, 5.8), "seconds": 6.0, "text": "Yaralı nöbetçiye yardım et", "phase": "YARALI NÖBETÇİYE ULAŞ"},
}
var _team_round := false
var chapter_title := ""
var relay_charge := 0.0
var _relay_beacon: Node3D
var _in_zone := false
var _relay_index := -1
const INTRO_LENGTH:= 11.0

const BROADCAST_LENGTH:= 9.0


const ACILIS_ANONSU_PATH:= "res://assets/audio/acilis_anonsu.wav"
const BROADCAST_TEXT:= "BU BİR TATBİKAT DEĞİLDİR.\n\nYıllık Arınma Gecesi birazdan başlıyor.\nSiren çaldığı andan şafağa kadar hiçbir kural geçerli değildir.\nPolis, itfaiye ve ambulans hizmetleri gece boyunca askıya alınmıştır.\n\nKapılarınızı kilitleyin. Sevdiklerinizi koruyun.\nTanrı hepimizi korusun."
var extract_pos := Vector3(-12.0, 0.0, -7.5)
const BUILD_SYSTEM:= preload("res://scripts/build_system.gd")
const EXTRACT_RADIUS:= 4.0
const EXTRACT_HOLD:= 25.0
enum Stage{CACHES, WAVES, EXTRACT, DONE}

var time_left:= NIGHT_LENGTH
var elapsed:= 0.0
var finished:= false
var won:= false
var stage:= Stage.CACHES
var wave:= 0
var wave_active:= false
var wave_break:= 0.0
var hold_left:= EXTRACT_HOLD
var rush_sent:= false
var player_side:= "defense"
var kills:= 0
var kill_credits:= 0
var score:= 0
var caches_found:= 0
var _objective_refresh:= 0.0
var _flash_alpha:= 0.0
var _phase_timer:= 0.0
var _layer: CanvasLayer
var _timer_label: Label
var _stats_label: Label
var _objective_label: Label
var _objective_title: Label
var _hud_items: Array[CanvasItem] = []
var _ring_shader: Shader
var _column_shader: Shader
var _phase_label: Label
var _flash: TextureRect
var _end_root: Control
var _end_title: Label
var _end_text: Label
var _restart_button: Button
var _fog_env: Environment
var _beacons:= {}
var _extract_beacon: Node3D
var _subtitle: Label
var _subtitle_timer:= 0.0
var _lines: Array = []
var _boss_root: Control
var _boss_bar: ColorRect
var _boss_label: Label
var _vignette: TextureRect
var _heart_timer:= 0.0
var _letterbox: Array[ColorRect] = []
var intro_active:= false
var _intro_time:= 0.0
var _intro_cam: Camera3D
var _siren: AudioStreamPlayer
var _siren_time:= 0.0
var broadcast_active:= false
var _broadcast_time:= 0.0
var _broadcast_root: Control
var _broadcast_body: Label
var _broadcast_count: Label
var _broadcast_live: Label
var _anons: AudioStreamPlayer
var _music: Node
## Hedef işareti, isabet işareti, imha satırları (savas_hud.gd)
var _battle: Control
var _caches_announced:= 0
var boss_spawned:= false
var boss_down:= false
var _arrived_said:= false
var _hold_root: Control
var _hold_bar: ColorRect
var _hold_label: Label
var _contested:= false
var _entered_said:= false
var _alarm_on:= false

func _ready() -> void:
	add_to_group("director")
	var manager:= get_node_or_null("/root/NetworkManager")
	if is_instance_valid(manager):
		player_side = str(manager.player_side)
	plan = Years.plan(NetworkManager.chapter)
	harbor = bool(plan.harbor)
	hold_left = float(plan.hold)
	chapter_title = "%s   •   %s" % [plan.date, plan.name]
	_team_round = NetworkManager.in_match
	if harbor:
		extract_pos = Harbor.BERTH
	_build_ui()
	_music = preload("res://scripts/muzik.gd").new()
	add_child(_music)
	if _defense() and not NetworkManager.in_match:
		var builder:= Node.new()
		builder.name = "BuildSystem"
		builder.set_script(BUILD_SYSTEM)
		add_child(builder)
	var world:= get_tree().root.find_child("WorldEnvironment", true, false)
	if world is WorldEnvironment:
		_fog_env = (world as WorldEnvironment).environment
	call_deferred("_tune_performance")
	call_deferred("_place_beacons")
	call_deferred("_setup_atmosphere")
	if not NetworkManager.in_match:
		call_deferred("_start_intro")
	var intro:= chapter_title + "\n" + ("Karakolun erzak ve cephanesini topla, saldırı dalgalarını püskürt, komuta noktasını şafağa kadar tut." if _defense() else "Kapıdan gir, karakolun cephane ve erzağını ele geçir, karşı saldırıyı kır, komuta noktasını tut.")
	if harbor:
		intro = chapter_title + "\nİkmali topla, %s panoya güç ver ve feribotu koru." % _count_word(plan.waves.size())
	var mobile_input:= get_node_or_null("/root/MobileInputManager")
	if is_instance_valid(mobile_input) and mobile_input.has_method("has_gamepad") and mobile_input.has_gamepad():
		intro += "\nKOL: Sol çubuk yürü (L3 koş) • Sağ çubuk bak • X/LT vur • RT ateş • B doldur • RB molotof • A ara • ▼ ilk yardım • ▲ fener • Y çanta • START durdur"
	_show_phase(intro, 7.0)
	_update_objective()


func _setup_atmosphere() -> void:
	if _fog_env != null:
		var sky:= Sky.new()
		var sky_mat:= PanoramaSkyMaterial.new()
		sky_mat.panorama = load("res://assets/gercek/harita/gok_gece.jpg")
		sky.sky_material = sky_mat
		_fog_env.sky = sky
		_fog_env.background_mode = Environment.BG_SKY
		_fog_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var sfx:= get_node_or_null("/root/Sfx")
	if sfx != null:
		sfx.loop("wind", self, -20.0)
		_siren = sfx.loop("siren", self, -34.0 if broadcast_active else -14.0)
		_siren_time = 14.0

func _start_intro() -> void:
	if SaveManager.resume_pending:
		SaveManager.resume_pending = false
		if SaveManager.load_game():
			_show_phase("KAYIT YÜKLENDİ", 1.5)
			return
	var player:= get_tree().get_first_node_in_group("player") as Node3D
	if player == null or finished:
		return
	intro_active = true
	_intro_time = 0.0
	player.set("controls_locked", true)
	_intro_cam = Camera3D.new()
	_intro_cam.fov = 60.0
	get_tree().current_scene.add_child(_intro_cam)
	_intro_cam.make_current()
	for bar in _letterbox:
		bar.visible = true
	_update_intro(0.0)
	_start_broadcast()
	_warm_up_shaders()


func _warm_up_shaders() -> void:
	if _intro_cam == null:
		return
	var holder:= Node3D.new()
	holder.name = "ShaderWarmUp"
	_intro_cam.add_child(holder)
	holder.position = Vector3(0.0, -0.9, -3.2)
	var variants:= [
		["raider_punk", 0, "bat"], ["raider_casual", 1, "pistol"], ["swat", -2, "pistol"],
		["raider_worker", 2, "bat"], ["boss_suit", 4, "bat"], ["defender_f", -2, "bat"],
		["raider_punk_f", 5, "makineli"], ["survivor", -2, "shotgun"], ["swat", -2, "tufek"], ["defender_f", -2, "kalas"], ["raider_denim", 3, "durbunlu"], ["raider_casual", 6, "none"]
	]
	for i in range(variants.size()):
		var v: Array = variants[i]
		var model_node:= Node3D.new()
		model_node.set_script(HUMAN_MODEL_SCRIPT)
		model_node.set("model", v[0])
		model_node.set("mask_style", v[1])
		model_node.set("weapon", v[2])
		holder.add_child(model_node)
		model_node.position = Vector3((float(i) - 4.0) * 0.45, 0.0, - float(i % 2) * 0.4)
	var omni:= OmniLight3D.new()
	omni.light_color = Color(1.0, 0.7, 0.35)
	omni.omni_range = 6.0
	holder.add_child(omni)
	omni.position = Vector3(0.0, 1.2, 0.8)
	var spot:= SpotLight3D.new()
	spot.spot_range = 8.0
	holder.add_child(spot)
	spot.position = Vector3(0.0, 1.4, 1.5)

	# İz, delik, kan, kovan ve namlu alevi de ilk atıştan önce bir kez çizilir.
	var layer: Node = preload("res://scripts/iz_katmani.gd").of(get_tree().current_scene)
	if layer != null:
		var front:= holder.global_position + Vector3(0, 1.2, 0)
		layer.streak(front, front + holder.global_basis.x * 4.0, Color(1.0, 0.72, 0.34))
		layer.shell(front, Vector3.RIGHT, Vector3.ZERO)
		layer.hole(front, Vector3.UP, 0.05)
		layer.pool(front, 0.05)
	var flash:= preload("res://scripts/namlu.gd").new()
	holder.add_child(flash)
	flash.position = Vector3(0.4, 1.1, 0.2)
	flash.flash(0.4, true)
	# Efekt gölgelendiricileri ilk atışta takılmasın diye ilk karelerde bir kez çizilir.
	EFEKT.muzzle(holder, holder.global_position + Vector3(0, 1, 0), Vector3.UP, 0.4, false)
	EFEKT.blood(holder, holder.global_position + Vector3(0.3, 1, 0))
	EFEKT.impact(holder, holder.global_position + Vector3(-0.3, 1, 0), Vector3.UP)
	var flame := EFEKT.flame(0.6)
	holder.add_child(flame)

	var glyphs:= CanvasLayer.new()
	holder.add_child(glyphs)
	var alphabet:= "ABCÇDEFGĞHIİJKLMNOÖPRSŞTUÜVYZQWX abcçdefgğhıijklmnoöprsştuüvyzqwx 0123456789:/•—!?.,%…-+()"
	var sizes:= [[FONTS.title(), 30], [FONTS.title(), 40], [FONTS.title(), 44], [FONTS.title(), 48], [FONTS.body(), 14], [FONTS.body(), 16], [FONTS.body(), 15], [FONTS.body(), 17], [FONTS.body(), 18], [FONTS.body(), 19], [FONTS.body(), 20], [FONTS.body(), 24]]
	for i in range(sizes.size()):
		var label:= Label.new()
		label.text = alphabet
		label.add_theme_font_override("font", sizes[i][0])
		label.add_theme_font_size_override("font_size", sizes[i][1])
		label.modulate = Color(1, 1, 1, 0.01)
		label.position = Vector2(0, 40 * i)
		glyphs.add_child(label)

	get_tree().create_timer(1.5).timeout.connect(holder.queue_free)

func _tune_performance() -> void:
	var scene_root: Node = get_tree().current_scene
	if scene_root == null or not scene_root.is_ancestor_of(self):
		scene_root = get_parent().get_parent() if get_parent() != null and get_parent().get_parent() != null else get_parent()
	HUMAN_MODEL_SCRIPT.preload_all()
	PerformanceTuning.apply(scene_root)


func _start_broadcast() -> void:
	broadcast_active = true
	_broadcast_time = 0.0
	if _broadcast_root != null:
		_broadcast_root.visible = true
		_broadcast_root.modulate.a = 1.0
		_broadcast_body.visible_ratio = 0.0
		_broadcast_count.text = ""
	if is_instance_valid(_siren):
		_siren.volume_db = -34.0


	if bool(Engine.get_meta("rn_anons_heard", false)):
		Engine.set_meta("rn_anons_heard", false)
		# Konuk, anonsu daha önce duysa bile oda sahibinin başlangıç işaretini bekler.
		if _team_round and not NetworkManager.is_host:
			_broadcast_root.hide()
			broadcast_active = false
		else:
			call_deferred("skip_intro")
		return
	if not _play_anons():
		_sfx("eas", -6.0)


func _play_anons() -> bool:
	var stream:= load(ACILIS_ANONSU_PATH) as AudioStream
	if stream == null:
		return false
	if not is_instance_valid(_anons):
		_anons = AudioStreamPlayer.new()
		_anons.name = "AcilisAnonsu"
		add_child(_anons)
	_anons.stream = stream
	_anons.volume_db = 0.0
	_anons.play()
	return true

func _anons_playing() -> bool:
	return is_instance_valid(_anons) and _anons.playing

func _update_broadcast(delta: float) -> void:
	_broadcast_time += delta
	if _broadcast_root == null:
		_end_broadcast()
		return

	_broadcast_body.visible_ratio = clampf((_broadcast_time - 1.2) / 4.6, 0.0, 1.0)
	_broadcast_live.modulate.a = 1.0 if int(_broadcast_time * 2.0) % 2 == 0 else 0.25
	var countdown_start:= BROADCAST_LENGTH - 3.0
	if _broadcast_time >= countdown_start:
		var n:= 3 - int(_broadcast_time - countdown_start)
		var text:= "ARINMA BAŞLIYOR  %d" % maxi(n, 1)
		if _broadcast_count.text != text:
			_broadcast_count.text = text
			if not _anons_playing():
				_sfx("radio", -8.0)
	if is_instance_valid(_siren) and not _anons_playing():
		_siren.volume_db = lerpf(-34.0, -14.0, clampf((_broadcast_time - countdown_start) / 3.0, 0.0, 1.0))
	if _broadcast_time >= BROADCAST_LENGTH:
		_end_broadcast()

func _end_broadcast() -> void:
	if not broadcast_active:
		return
	broadcast_active = false
	if _broadcast_root != null:
		var fade:= _broadcast_root.create_tween()
		fade.tween_property(_broadcast_root, "modulate:a", 0.0, 0.6)
		fade.tween_callback(_broadcast_root.hide)
	if is_instance_valid(_siren):
		_siren.volume_db = -34.0 if _anons_playing() else -14.0
	_siren_time = 14.0
	if not _anons_playing():
		_sfx("horn", -6.0)
	_show_phase("RESET NIGHT\n" + chapter_title, 5.0)
	if harbor:
		say("DENİZ (kaptan)", "Üç sandığı bul. Panolara güç gelene kadar feribot kalkamaz.", 4.5)
		say("DENİZ (kaptan)", str(plan.news), 5.5)
		return
	say("SELİM (telsiz)" if _defense() else "REİS (telsiz)", "Siren çaldı! Karakolda üç ikmal sandığı var: cephanelik, koğuş ve kamyon. Çete kapıya dayanmadan topla!" if _defense() else "Karakolun kapısı açık kaldı. İçerideki üç ikmal sandığını al, nöbetçileri dağıt.", 6.0)
	say("SELİM (telsiz)" if _defense() else "REİS (telsiz)", str(plan.news), 5.5)

func skip_intro() -> void:
	if not intro_active:
		return
	intro_active = false
	_end_broadcast()
	var player:= get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		player.set("controls_locked", false)
		var cam:= player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
		if cam != null:
			cam.make_current()
	if is_instance_valid(_intro_cam):
		_intro_cam.queue_free()
	for bar in _letterbox:
		bar.visible = false

func _update_intro(delta: float) -> void:

	if broadcast_active:
		_update_broadcast(delta)
		delta = 0.0
	_intro_time += delta
	var player:= get_tree().get_first_node_in_group("player") as Node3D
	if player == null or not is_instance_valid(_intro_cam):
		skip_intro()
		return

	var t:= clampf(_intro_time / INTRO_LENGTH, 0.0, 1.0)
	var e:= t * t * (3.0 - 2.0 * t)
	var angle:= lerpf(-0.9, 0.35, e)
	var radius:= lerpf(26.0, 4.5, e)
	var height:= lerpf(16.0, 2.3, e)
	var focus:= player.global_position + Vector3(0, lerpf(4.0, 1.4, e), 0)
	_intro_cam.global_position = focus + Vector3(sin(angle) * radius, height - focus.y + player.global_position.y, cos(angle) * radius)
	if harbor and t < 0.73:
		var glide := smoothstep(0.0, 0.73, t)
		_intro_cam.global_position = Vector3(-12,12,1).lerp(_intro_cam.global_position, glide)
		focus = Vector3(2,3,-28).lerp(focus,glide)
	_intro_cam.look_at(focus, Vector3.UP)
	if _intro_time >= INTRO_LENGTH and (not _team_round or NetworkManager.is_host):
		skip_intro()

func _input(event: InputEvent) -> void:
	if not intro_active or (NetworkManager.in_match and not NetworkManager.is_host):
		return
	var pressed: bool = (event is InputEventKey and event.pressed) or (event is InputEventScreenTouch and event.pressed) or (event is InputEventJoypadButton and event.pressed) or (event is InputEventMouseButton and event.pressed)
	if pressed and _intro_time + _broadcast_time > 1.0:
		skip_intro()
		get_viewport().set_input_as_handled()


func say(speaker: String, text: String, seconds:= 4.5) -> void:
	_lines.append([speaker, text, seconds])
	if _subtitle_timer <= 0.0:
		_next_line()

func _next_line() -> void:
	if _lines.is_empty() or _subtitle == null:
		return
	var line: Array = _lines.pop_front()
	_subtitle.text = "%s:  %s" % [line[0], line[1]]
	_subtitle_timer = float(line[2])
	_subtitle.modulate.a = 1.0
	var sfx:= get_node_or_null("/root/Sfx")
	if sfx != null:
		sfx.play("radio", -10.0)

func hit_marker(kill: bool, head:= false) -> void:
	if is_instance_valid(_battle):
		_battle.hit(kill, head)
	_sfx("hit_tick" if not kill else "kill_tick", -13.0 if not kill else -8.0)

## Gecenin müziği: lider ayaktaysa lider parçası, dalgada hareketli, arada sakin.
func _update_music() -> void:
	if not is_instance_valid(_music):
		return
	var next:= "calm"
	if finished or intro_active or _anons_playing() or broadcast_active:
		next = ""
	elif is_instance_valid(_boss_root) and _boss_root.visible:
		next = "boss"
	elif (stage == Stage.WAVES and wave_active) or (stage == Stage.EXTRACT and rush_sent):
		next = "wave"
	if _music.state != next:
		_music.play(next)

func _count_word(n: int) -> String:
	return ["", "bir", "iki", "üç", "dört", "beş"][clampi(n, 0, 5)]

func on_boss_down(who := "LİDER") -> void:
	score += 1000
	_show_phase("%s DÜŞTÜ!" % who, 3.0)
	for other in get_tree().get_nodes_in_group("bosses"):
		if is_instance_valid(other) and not bool(other.get("dead")):
			say("SELİM (telsiz)" if _defense() else "REİS (telsiz)", "Biri düştü, öteki hâlâ ayakta! Onu da indir!", 4.0)
			return
	boss_down = true
	say("SELİM (telsiz)" if _defense() else "REİS (telsiz)", "Lideri indirdin! Kalanları temizle, sonra kontrol noktasına koş!" if _defense() else "Komutanları düştü! Kalanları dağıt, kontrol noktasını al!", 5.0)

func _story_process(delta: float) -> void:
	if intro_active:
		_update_intro(delta)
	for item in _hud_items:
		if is_instance_valid(item) and item.visible == intro_active:
			item.visible = not intro_active
	if _subtitle_timer > 0.0:
		_subtitle_timer -= delta
		if _subtitle_timer < 0.6:
			_subtitle.modulate.a = clampf(_subtitle_timer / 0.6, 0.0, 1.0)
		if _subtitle_timer <= 0.0:
			_next_line()
	if _anons_playing() and is_instance_valid(_siren):
		_siren.volume_db = -50.0
		_siren_time = 0.05
	elif _siren_time > 0.0 and is_instance_valid(_siren):
		_siren_time -= delta
		if _siren_time < 4.0:
			_siren.volume_db = lerpf(-50.0, -14.0, clampf(_siren_time / 4.0, 0.0, 1.0))
		if _siren_time <= 0.0:
			_siren.stop()

	_update_music()

	var player:= get_tree().get_first_node_in_group("player")
	if is_instance_valid(player) and is_instance_valid(_vignette):
		var ratio:= float(player.get("health")) / maxf(1.0, float(player.get("max_health")))
		var low:= clampf((0.35 - ratio) / 0.35, 0.0, 1.0)
		_vignette.modulate.a = low * (0.62 + 0.22 * sin(elapsed * 6.0))
		if low > 0.0 and not bool(player.get("dead")):
			_heart_timer -= delta
			if _heart_timer <= 0.0:
				_heart_timer = 0.95
				var sfx:= get_node_or_null("/root/Sfx")
				if sfx != null:
					sfx.play("heartbeat", -4.0)

	var bosses:= get_tree().get_nodes_in_group("bosses")
	var boss: Node = null
	for b in bosses:
		if is_instance_valid(b) and not bool(b.get("dead")):
			boss = b
	if is_instance_valid(_boss_root):
		_boss_root.visible = boss != null
		if boss != null:
			_boss_label.text = str(boss.get("display_name"))
			_boss_bar.size.x = 356.0 * clampf(float(boss.get("health")) / maxf(1.0, float(boss.get("max_health"))), 0.0, 1.0)

func _apply_dawn() -> void:
	if _fog_env != null:
		if _fog_env.sky != null and _fog_env.sky.sky_material is PanoramaSkyMaterial:
			(_fog_env.sky.sky_material as PanoramaSkyMaterial).panorama = load("res://assets/gercek/harita/gok_safak.jpg")
		var map:= get_tree().get_first_node_in_group("karakol_map")
		if map != null and is_instance_valid(map.get("gercek")):
			map.gercek.set_param("ek_isik", Vector3(0.62, 0.50, 0.44))
		_fog_env.ambient_light_color = Color(0.8, 0.68, 0.6)
		_fog_env.ambient_light_energy = 1.0
		_fog_env.fog_light_color = Color(0.85, 0.6, 0.45)
		_fog_env.fog_density = 0.012
	var moon:= get_tree().root.find_child("Moonlight", true, false) as DirectionalLight3D
	if moon != null:
		moon.light_color = Color(1.0, 0.78, 0.58)
		moon.light_energy = 2.2
		moon.rotation_degrees = Vector3(-14, -60, 0)

func _defense() -> bool:
	return player_side != "attack"

func get_intensity() -> float:
	match stage:
		Stage.CACHES:
			return 0.08 * caches_found
		Stage.WAVES:
			return minf(0.86, 0.3 + 0.54 * float(wave) / maxf(1.0, float(plan.waves.size())))
		_:
			return 0.9

func allows_trickle() -> bool:
	if intro_active:
		return false
	return stage == Stage.CACHES or (stage == Stage.WAVES and not wave_active)

func get_objective_position() -> Vector3:
	var player:= get_tree().get_first_node_in_group("player") as Node3D
	if stage == Stage.CACHES:
		var best:= Vector3.INF
		for container in get_tree().get_nodes_in_group("loot_containers"):
			if not is_instance_valid(container) or bool(container.get("searched")):
				continue
			var pos: Vector3 = container.global_position
			if best == Vector3.INF or (player != null and player.global_position.distance_to(pos) < player.global_position.distance_to(best)):
				best = pos
		return best
	if not harbor and stage == Stage.WAVES and not wave_active and _task_now() != "":
		return TASKS[_task_now()]["pos"]
	if harbor and stage == Stage.WAVES:
		if not wave_active:
			return Harbor.RELAYS[clampi(wave,0,Harbor.RELAYS.size()-1)]
		var target := Vector3.INF
		var best := INF
		for body in get_tree().get_nodes_in_group("enemies"):
			if body.hunting and not body.dead and player != null:
				var dist := player.global_position.distance_squared_to(body.global_position)
				if dist < best:
					best = dist
					target = body.global_position
		return target
	if stage == Stage.EXTRACT:
		return extract_pos
	return Vector3.INF

func register_kill(points: int, head:= false, kind:= "", title:= "") -> void:
	if finished:
		return
	var reward:= PlayerProfile.reward_kill(points)
	if head:
		reward.x += 50
	if is_instance_valid(_battle):
		_battle.kill(title if title != "" else str(KIND_NAMES.get(kind, "Saldırgan" if _defense() else "Nöbetçi")), head, reward.x)
	kills += 1
	score += reward.x
	kill_credits += reward.y
	if NetworkManager.live and NetworkManager.is_host:
		NetworkManager.cue.rpc("reward",points,Vector3.ZERO)
	if PlayerProfile.stat("kills") % 5 == 0:
		var hud:= get_tree().get_first_node_in_group("hud")
		if hud:
			hud.show_message("5 İMHA  •  +150 BONUS KREDİ")

func on_player_hit(amount: float) -> void:
	_flash_alpha = clampf(0.25 + amount / 40.0, 0.25, 0.6)

func player_died() -> void:
	if NetworkManager.in_match:
		var player := get_tree().get_first_node_in_group("player")
		player._notify("Yaralandın. Ekip ayakta kalırsa 9 saniye sonra dönersin.")
		return
	_end(false)

func _process(delta: float) -> void:
	_story_process(delta)
	tick(delta)


func tick(delta: float) -> void:
	if finished or intro_active or (NetworkManager.in_match and not NetworkManager.live):
		return
	if NetworkManager.in_match and not NetworkManager.is_host:
		_render_status(delta)
		return
	elapsed += delta
	time_left = maxf(1.0, NIGHT_LENGTH - elapsed)
	_objective_refresh -= delta
	if _objective_refresh <= 0.0:
		_objective_refresh = 0.25
		_update_objective()
		_update_alarm()
	if stage == Stage.EXTRACT:
		_tick_extraction(delta)
	elif harbor:
		_harbor_tick(delta)
	else:
		_outpost_tick(delta)
	_render_status(delta)

func _render_status(delta: float) -> void:
	var secs := ceili(hold_left)
	var minutes := (20*60 + mini(659, floori(elapsed*660.0/NIGHT_LENGTH))) % 1440
	if is_instance_valid(_timer_label):
		_timer_label.text = ("ŞAFAĞA  %02d" % secs) if stage == Stage.EXTRACT else ("GECE  %02d:%02d" % [minutes / 60, minutes % 60])
		_stats_label.text = "İMHA %d   •   SKOR %d   •   +%d KREDİ" % [kills, score, kill_credits]
	if _flash_alpha > 0.0:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 0.9)
		_flash.modulate.a = clampf(_flash_alpha * 1.5, 0.0, 1.0)
	if _phase_timer > 0.0:
		_phase_timer -= delta
		_phase_label.modulate.a = clampf(_phase_timer, 0.0, 1.0)
	if _fog_env != null:
		var haze := Color(0.20, 0.21, 0.24) if plan.weather == "fog" else Color(0.10, 0.10, 0.13)
		_fog_env.fog_light_color = haze.lerp(Color(0.17, 0.075, 0.065), get_intensity() * (0.45 if plan.weather == "fog" else 1.0))


func _outpost_tick(delta: float) -> void:
	match stage:
		Stage.CACHES:
			if caches_found > _caches_announced:
				_caches_announced = caches_found
				_sfx("objective", -6.0)
				if caches_found == 1:
					say("SELİM (telsiz)" if _defense() else "REİS (telsiz)", "Güzel, birini buldun! İki tane daha var. Maskelilere dikkat et." if _defense() else "Bir sandık bizde. Devam et.", 4.5)
				elif caches_found == 2:
					say("SELİM (telsiz)" if _defense() else "REİS (telsiz)", "Son sandık kaldı. Öncüleri sokağın başına geldi, acele et!" if _defense() else "Son sandığı al, milisler toparlanıyor.", 4.5)
			if caches_found >= SUPPLY_CACHE_GOAL:
				score += SUPPLY_CACHE_REWARD
				stage = Stage.WAVES
				wave_break = 4.0
				_show_phase("SANDIKLAR TAMAM — " + ("SALDIRGANLAR GELİYOR!" if _defense() else "SAVUNMA KARŞI SALDIRIYA GEÇİYOR!"), 4.0)
				say("SELİM (telsiz)" if _defense() else "REİS (telsiz)", "Geliyorlar! Arabaların arkasına siper al ve onları püskürt!" if _defense() else "Milisler karşı saldırıda! Siper al!", 4.5)
		Stage.WAVES:
			if wave_active:
				if _wave_alive() == 0:
					wave_active = false
					score += 400 * wave
					if wave >= plan.waves.size():
						stage = Stage.EXTRACT
						_show_extract_beacon()
						_show_phase("DALGALAR PÜSKÜRTÜLDÜ — " + ("KOMUTA NOKTASINA GEÇ!" if _defense() else "KOMUTA NOKTASINI ELE GEÇİR!"), 4.5)
					else:
						wave_break = float(plan.breather) * (1.0 if _defense() else 0.6)
						_show_phase("DALGA %d TEMİZLENDİ — NEFES AL, MALZEME TOPLA" % wave, 3.5)
			else:
				if _task_now() != "":
					_task_tick(delta)
					return
				wave_break -= delta
				if wave_break <= 0.0:
					wave += 1
					wave_active = true
					var last: bool = wave >= plan.waves.size()
					var leader:= "İKİ LİDER GELİYOR!" if plan.bosses > 1 else ("%s GELİYOR!" % plan.boss if _defense() else "YÜZBAŞI GELİYOR!")
					_show_phase("DALGA %d / %d — %s" % [wave, plan.waves.size(), leader if last else ("MASKELİ ÇETE GELİYOR!" if _defense() else "MİLİSLER GELİYOR!")], 3.5)

					_sfx("horn", -4.0)
					if wave == 2 and not last:
						say("SELİM (telsiz)" if _defense() else "REİS (telsiz)", "Dikkat, silahlı olanlar var! Açıkta durma, hareket et!" if _defense() else "Milislerin tüfekçileri var, açıkta durma!", 4.0)
					elif last:
						say("%s (megafon)" % plan.boss if _defense() else "YÜZBAŞI DEMİR (megafon)", "Karakol! Bu gece duvarlarınız size yetmeyecek!" if _defense() else "Bu karakola kimse giremez! Geri çekilin!", 5.0)
					_send_wave(wave - 1, last)
					boss_spawned = boss_spawned or last

func _focus_end() -> void:
	var button := _next_button if _next_button.visible else _restart_button
	if button.is_inside_tree():
		button.grab_focus()

func _team_inside(point: Vector3, radius: float) -> bool:
	var players := get_tree().get_nodes_in_group("player")
	if NetworkManager.in_match:
		players.append_array(get_tree().get_nodes_in_group("teammates"))
	for member in players:
		if member.dead or member.is_queued_for_deletion():
			continue
		var diff: Vector3 = member.global_position - point
		if Vector2(diff.x, diff.z).length_squared() <= radius * radius:
			return true
	return false

func _tick_extraction(delta: float) -> void:
	_in_zone = _team_inside(extract_pos, EXTRACT_RADIUS)
	if _in_zone:
		if not _arrived_said:
			_arrived_said = true
			if harbor:
				say("DENİZ (kaptan)", "Motorlar çalıştı. Halatları çözüyoruz, iskeleden ayrılma!", 4.5)
			else:
				say("SELİM (telsiz)" if _defense() else "REİS (telsiz)", "Kontrol noktasındasın! Şafağa az kaldı, dayan!", 4.5)
		# Son saldırı yılına göre bir ya da iki parça gelir; ikincisi süre yarılanınca başlar.
		var passed := 1.0 - hold_left / float(plan.hold)
		if rushes < plan.rush.size() and passed >= float(rushes) / plan.rush.size():
			_show_phase(("İSKELEYİ KORU!" if harbor else "ŞAFAĞA KADAR DAYAN!") if rushes == 0 else "BİR SALDIRI DAHA GELİYOR!", 3.5)
			_spawn_wave(int(plan.rush[rushes]), 2 if harbor or plan.chapter > 2 else 0, false, {"shield": plan.shields[0], "sniper": mini(1, plan.snipers[0])})
			rushes += 1
			rush_sent = true
		_contested = _enemy_in_zone()
		hold_left = maxf(0.0, hold_left - delta * (0.4 if _contested else 1.0))
		if hold_left <= 0.0:
			stage = Stage.DONE
			_end(true)
			return
	_update_hold_bar(_in_zone)

func _harbor_tick(delta: float) -> void:
	if stage == Stage.CACHES:
		if caches_found > _caches_announced:
			_caches_announced = caches_found
			_sfx("objective", -6.0)
		if caches_found < SUPPLY_CACHE_GOAL:
			return
		score += SUPPLY_CACHE_REWARD
		stage = Stage.WAVES
		_show_phase("BATI PANOSUNA GİT", 2.7)
		say("DENİZ (kaptan)", "Önce batı, sonra doğu%s. Her panonun yanında altı saniye bekle." % (", en son güney" if plan.waves.size() > 2 else ""), 4.0)
		_update_objective()
		return
	if wave_active:
		if _wave_alive() > 0:
			return
		score += 450 * wave
		wave_active = false
		relay_charge = 0.0
		if wave >= plan.waves.size():
			stage = Stage.EXTRACT
			_show_extract_beacon()
			_show_phase("FERİBOT HAZIR   /   İSKELEYE GİT",3.6)
		else:
			_show_phase("%s HATTI AÇIK   /   %s PANOSUNA GİT" % [Harbor.RELAY_NAMES[wave - 1], Harbor.RELAY_NAMES[wave]],3.0)
		_update_objective()
		return
	if _team_inside(Harbor.RELAYS[wave],Harbor.SIGNAL_RADIUS):
		relay_charge += delta
	else:
		relay_charge = maxf(0.0, relay_charge - delta * 0.5)
	if relay_charge >= Harbor.RELAY_SECONDS:
		relay_charge = Harbor.RELAY_SECONDS
		wave += 1
		wave_active = true
		boss_spawned = wave >= plan.waves.size()
		_sfx("horn", -6.0)
		_show_phase("PANO %d ÇALIŞIYOR   /   %s" % [wave, "HATTI SAVUN" if not boss_spawned else ("İKİ LİDER GELİYOR!" if plan.bosses > 1 else "%s GELİYOR!" % (plan.boss if _defense() else "YÜZBAŞI"))], 3.0)
		_send_wave(wave - 1, boss_spawned)
		_update_objective()

# ------------------------------------------------------------------ yılın görevleri

func _task_now() -> String:
	if harbor or stage != Stage.WAVES or wave_active or (task_mask >> (wave + 1)) & 1 == 1:
		return ""
	return str(plan.tasks.get(wave + 1, ""))

func _task_tick(delta: float) -> void:
	var kind := _task_now()
	var task: Dictionary = TASKS[kind]
	if relay_charge <= 0.0 and not _warned.has("%s%d" % [kind, wave]):
		_warned["%s%d" % [kind, wave]] = true
		_show_phase(str(task["phase"]), 3.0)
		if kind == "generator":
			say("SELİM (telsiz)" if _defense() else "REİS (telsiz)", "Karanlıkta dalgayı karşılayamayız. Binaların arasındaki jeneratörü çalıştır!", 4.5)
		else:
			say("SELİM (telsiz)" if _defense() else "REİS (telsiz)", "Doğu avluda bir nöbetçimiz yaralı. Yanına git, ayağa kalkarsa bizimle savaşır.", 4.5)
	if _team_inside(task["pos"], Harbor.SIGNAL_RADIUS):
		relay_charge += delta
	else:
		relay_charge = maxf(0.0, relay_charge - delta * 0.5)
	if relay_charge >= float(task["seconds"]):
		relay_charge = 0.0
		task_mask |= 1 << (wave + 1)
		wave_break = maxf(wave_break, 5.0)
		score += 300
		_sfx("objective", -5.0)
		_update_objective()

## Biten görevin etkisi. Ekip oyununda konuk telefonlarda da bu çalışır (task_mask ağdan gelir).
func _sync_tasks() -> void:
	# Temizlenen her dalganın fişeği; ekipte herkes kendi telefonunda alır.
	var cleared := wave - int(wave_active)
	if cleared > _fed:
		var player := get_tree().get_first_node_in_group("player")
		if player != null and int(plan.resupply) > 0:
			player.add_ammo(int(plan.resupply) * (cleared - _fed))
		_fed = cleared
	if task_mask == _mask_seen:
		return
	var map := get_tree().get_first_node_in_group("karakol_map")
	for before in plan.tasks:
		var bit := 1 << int(before)
		if task_mask & bit == 0 or _mask_seen & bit != 0 or map == null:
			continue
		if plan.tasks[before] == "generator":
			map.set_power(true)
			_show_phase("ELEKTRİK GELDİ", 2.5)
		else:
			map.rescue_wounded(not NetworkManager.in_match)
			if NetworkManager.in_match:
				var player := get_tree().get_first_node_in_group("player")
				if player != null:
					player.add_first_aid(1)
			_show_phase("NÖBETÇİ AYAKTA" if not NetworkManager.in_match else "NÖBETÇİ KURTULDU  •  +1 İLK YARDIM", 2.5)
	_mask_seen = task_mask

func _send_wave(index: int, last: bool) -> void:
	var extra := {"shield": plan.shields[index], "thrower": plan.throwers[index], "sniper": plan.snipers[index], "bosses": plan.bosses if last else 0}
	_warn("shield", extra, "Kalkanlılar geliyor! Önden mermi işlemez. Sopayla kalkanı indir ya da yanlarından dolaş.")
	_warn("thrower", extra, "Molotofçu var! Yer kızarınca hemen oradan çık.")
	_warn("sniper", extra, "Keskin nişancı! Kızıl ışık sana değerse siper al ya da koş.")
	_spawn_wave(int(plan.waves[index]), int(plan.gunners[index]), last, extra)

func _warn(kind: String, extra: Dictionary, text: String) -> void:
	if int(extra[kind]) > 0 and not _warned.has(kind):
		_warned[kind] = true
		say("DENİZ (kaptan)" if harbor else ("SELİM (telsiz)" if _defense() else "REİS (telsiz)"), text, 4.5)

func _update_relay() -> void:
	var next := wave if harbor and stage == Stage.WAVES and not wave_active else -1
	var spot := Vector3.INF
	if next >= 0 and next < Harbor.RELAYS.size():
		spot = Harbor.RELAYS[next]
	elif _task_now() != "":
		next = 10 + wave
		spot = TASKS[_task_now()]["pos"]
	if next == _relay_index:
		return
	if is_instance_valid(_relay_beacon):
		_relay_beacon.queue_free()
	_relay_index = next
	if spot != Vector3.INF:
		_relay_beacon = _make_beacon(Color("#3ad7ed"),Harbor.SIGNAL_RADIUS,0.6,2.1)
		get_parent().add_child(_relay_beacon)
		_relay_beacon.position = spot

func _update_alarm() -> void:
	var map:= get_tree().get_first_node_in_group("karakol_map")
	if map == null:
		return
	var on:= (stage == Stage.WAVES and wave_active) or (stage == Stage.EXTRACT and rush_sent)
	if not harbor and not _defense() and not _entered_said:
		var player:= get_tree().get_first_node_in_group("player") as Node3D
		if player != null and map.has_method("is_inside") and map.is_inside(player.global_position):
			_entered_said = true
			_show_phase("KARAKOLA GİRİLDİ!", 2.5)
			_sfx("horn", -8.0)
			say("REİS (telsiz)", "İçerideyiz! Alarm çaldı, projektörler bizi arıyor. Sandıkları bulun!", 4.5)
		on = on or (_entered_said and stage == Stage.CACHES and elapsed < 40.0)
	if on != _alarm_on and map.has_method("set_alarm"):
		_alarm_on = on
		map.set_alarm(on)

func _wave_alive() -> int:
	var alive:= 0
	var spawner:= get_tree().current_scene.get_node_or_null("EnemySpawner") if get_tree().current_scene != null else null
	if spawner != null and spawner.has_method("pending"):
		alive += int(spawner.pending())
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy) and bool(enemy.get("hunting")):
			alive += 1
	return alive

func _spawn_wave(count: int, gunners:= 0, boss:= false, extra:= {}) -> void:
	var scene:= get_tree().current_scene
	if scene == null:
		return
	var spawner:= scene.get_node_or_null("EnemySpawner")
	if spawner != null and spawner.has_method("spawn_wave"):
		spawner.spawn_wave(count, gunners, boss, extra)

func _sfx(sound: String, volume_db:= 0.0) -> void:
	var sfx:= get_node_or_null("/root/Sfx")
	if sfx != null:
		sfx.play(sound, volume_db)

func _update_objective() -> void:
	var found:= 0
	var total:= 0
	for container in get_tree().get_nodes_in_group("loot_containers"):
		if not is_instance_valid(container):
			continue
		total += 1
		if bool(container.get("searched")):
			found += 1
			if _beacons.has(container):
				var beacon: Node3D = _beacons[container]
				if is_instance_valid(beacon):
					beacon.queue_free()
				_beacons.erase(container)
	caches_found = found
	_sync_tasks()
	_update_relay()
	if not is_instance_valid(_objective_label):
		return
	var title:= ""
	var text:= ""
	match stage:
		Stage.CACHES:
			title = "GÖREV 1/3"
			text = "%s (%d/%d)" % ["İkmal sandıklarını topla" if _defense() else "İkmal sandıklarını ele geçir", found, mini(SUPPLY_CACHE_GOAL, total)]
		Stage.WAVES:
			title = "GÖREV 2/3  •  DALGA %d/%d" % [mini(wave + (0 if wave_active else 1), plan.waves.size()), plan.waves.size()]
			text = "Saldırganları püskürt" if _defense() else "Karşı saldırıyı kır"
			if wave_active:
				text += "  •  kalan %d" % _wave_alive()
			elif _task_now() != "":
				var task: Dictionary = TASKS[_task_now()]
				text = "%s  •  %%%d" % [task["text"], int(100.0 * relay_charge / float(task["seconds"]))]
			else:
				text += "  •  sıradaki dalga %d sn" % int(ceil(maxf(0.0, wave_break)))
		Stage.EXTRACT:
			title = "GÖREV 3/3"
			var inside:= false
			var player:= get_tree().get_first_node_in_group("player") as Node3D
			if player != null:
				var flat:= player.global_position - extract_pos
				flat.y = 0.0
				inside = flat.length() <= EXTRACT_RADIUS
			if inside:
				text = "Komuta noktasını şafağa kadar tut" if _defense() else "Komuta noktasını tut"
			else:
				text = "Komuta noktasına geç" if _defense() else "Komuta noktasını ele geçir"
		_:
			title = chapter_title
			text = "Tamamlandı"
	if harbor:
		if stage == Stage.CACHES:
			title = "LİMAN    /    1 · İKMAL"
			text = "Liman sandıklarını topla   %d/3" % found
		elif stage == Stage.WAVES:
			title = "LİMAN    /    2 · GÜÇ HATTI"
			if wave_active:
				text = "Hattı savun   •   Kalan %d" % _wave_alive()
			else:
				text = "%s panosunda bekle   %d%%" % [["Batı", "Doğu", "Güney"][clampi(wave,0,2)], int(100 * relay_charge / Harbor.RELAY_SECONDS)]
		elif stage == Stage.EXTRACT:
			title = "LİMAN    /    3 · SON FERİBOT"
			text = "İskeleyi koru" if _in_zone else "Feribot iskelesine git"
	if is_instance_valid(_objective_title):
		_objective_title.text = title
	_objective_label.text = text

func _place_beacons() -> void:
	for container in get_tree().get_nodes_in_group("loot_containers"):
		if is_instance_valid(container) and not bool(container.get("searched")):
			var beacon:= _make_beacon(Color(1.0, 0.7, 0.28), 1.15, 0.55, 2.4)
			container.add_child(beacon)
			_beacons[container] = beacon

func _show_extract_beacon() -> void:
	var scene:= get_tree().current_scene
	if scene == null or is_instance_valid(_extract_beacon):
		return
	_extract_beacon = _make_beacon(Color(0.4, 1.0, 0.55), EXTRACT_RADIUS, 0.9, 3.4)
	scene.add_child(_extract_beacon)
	_extract_beacon.global_position = extract_pos

const RING_SHADER:= "\nshader_type spatial;\nrender_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;\nuniform vec4 tint : source_color = vec4(1.0, 0.7, 0.28, 1.0);\nuniform float strength = 0.85;\nvoid fragment() {\n    float d = length(UV - vec2(0.5)) * 2.0;\n    float edge = smoothstep(0.84, 0.92, d) * (1.0 - smoothstep(0.95, 1.0, d));\n    float p = fract(TIME * 0.42);\n    float wave = smoothstep(p - 0.14, p, d) * (1.0 - smoothstep(p, p + 0.025, d)) * (1.0 - p);\n    float fill = (1.0 - smoothstep(0.2, 0.95, d)) * 0.07;\n    ALBEDO = tint.rgb;\n    ALPHA = clamp((edge * 0.85 + wave * 0.5 + fill) * strength, 0.0, 1.0);\n}\n"


const COLUMN_SHADER:= "\nshader_type spatial;\nrender_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;\nuniform vec4 tint : source_color = vec4(1.0, 0.7, 0.28, 1.0);\nuniform float strength = 0.3;\nuniform float height = 2.4;\nvarying float vh;\nvoid vertex() {\n    vh = clamp(VERTEX.y / height + 0.5, 0.0, 1.0);\n}\nvoid fragment() {\n    float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));\n    float fade = pow(1.0 - vh, 1.8);\n    ALBEDO = tint.rgb;\n    ALPHA = clamp(fade * facing * facing * strength * (0.85 + 0.15 * sin(TIME * 2.2)), 0.0, 1.0);\n}\n"


func _make_beacon(color: Color, ring_radius: float, column_radius: float, column_height: float) -> Node3D:
	if _ring_shader == null:
		_ring_shader = Shader.new()
		_ring_shader.code = RING_SHADER
		_column_shader = Shader.new()
		_column_shader.code = COLUMN_SHADER
	var root:= Node3D.new()
	root.name = "ObjectiveBeacon"
	var ring:= MeshInstance3D.new()
	var plane:= PlaneMesh.new()
	plane.size = Vector2.ONE * ring_radius * 2.0
	ring.mesh = plane
	ring.position.y = 0.04
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring_mat:= ShaderMaterial.new()
	ring_mat.shader = _ring_shader
	ring_mat.set_shader_parameter("tint", color)
	ring.material_override = ring_mat
	root.add_child(ring)
	var column:= MeshInstance3D.new()
	var tube:= CylinderMesh.new()
	tube.top_radius = column_radius * 0.8
	tube.bottom_radius = column_radius
	tube.height = column_height
	tube.cap_top = false
	tube.cap_bottom = false
	tube.radial_segments = 24
	tube.rings = 1
	column.mesh = tube
	column.position.y = column_height * 0.5 + 0.02
	column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var column_mat:= ShaderMaterial.new()
	column_mat.shader = _column_shader
	column_mat.set_shader_parameter("tint", color)
	column_mat.set_shader_parameter("height", column_height)
	column.material_override = column_mat
	root.add_child(column)
	var light:= OmniLight3D.new()
	light.light_color = color
	light.light_energy = 1.0
	light.omni_range = maxf(3.5, ring_radius + 1.0)
	light.position.y = 0.9
	root.add_child(light)
	return root

func _show_phase(text: String, seconds: float) -> void:
	if _phase_label == null:
		return
	_phase_label.text = text
	_phase_timer = seconds
	_phase_label.modulate.a = 1.0

func _end(victory: bool) -> void:
	if is_instance_valid(_hold_root):
		_hold_root.visible = false
	if finished:
		return
	finished = true
	if NetworkManager.live and NetworkManager.is_host:
		NetworkManager.round_over.rpc(victory,NetworkManager.team._stats())
	won = victory
	if is_instance_valid(_music):
		_music.play("")
		_music.sting("vurgu_safak.ogg" if victory else "vurgu_kayip.ogg")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	skip_intro()
	if victory:
		_apply_dawn()
		if is_instance_valid(_siren):
			_siren.volume_db = -12.0
			_siren.play()
		_subtitle.text = "ULUSAL YAYIN:  Arınma Gecesi sona ermiştir. Tüm vatandaşlar normal hayatlarına dönebilir."
		_subtitle.modulate.a = 1.0
		_subtitle_timer = 999.0
		_lines.clear()
	var survived:= int(elapsed)
	var final_score:= score + (1500 if victory else 0)
	var stars:= 0
	var player_node:= get_tree().get_first_node_in_group("player")
	if victory:
		stars = 1
		if player_node != null and float(player_node.get("health")) >= float(player_node.get("max_health")) * 0.5:
			stars += 1
		if kills >= _star_kills():
			stars += 1
	var before:= Years.open_until()
	var best:= _save_record(final_score, victory, stars)
	var star_line:= "★".repeat(stars) + "☆".repeat(3 - stars)
	var reward_line:= ""
	var profile:= get_node_or_null("/root/PlayerProfile")
	if is_instance_valid(profile):
		var side:= "defense"
		var session:= get_node_or_null("/root/NetworkManager")
		if is_instance_valid(session):
			side = str(session.player_side)
		var gained: Dictionary = profile.finish_match(kills, caches_found, wave if victory else maxi(wave - 1, 0), victory, side, 150 * (int(plan.chapter) - 1))
		reward_line = "\n+%s KREDİ   •   +%d XP%s" % [profile.format_number(int(gained["credits"]) + kill_credits), int(gained["xp"]), "   •   SEVİYE %d!" % int(profile.level) if int(gained["levels"]) > 0 else ""]
	_end_title.text = ("%s\nŞAFAK DOĞDU" % plan.date) if victory else ("%s\nARINMA SENİ ALDI" % plan.date)
	_end_title.add_theme_color_override("font_color", Color("#7fd18b") if victory else Color("#ff5b55"))
	_end_text.text = star_line + "\n\nSüre: %02d:%02d\nÖldürülen: %d\nSandıklar: %d/%d  •  Dalga: %d/%d\nSkor: %d\nREKOR: %d%s%s" % [floori(survived / 60.0), survived % 60, kills, caches_found, SUPPLY_CACHE_GOAL, wave, plan.waves.size(), final_score, best, reward_line, ("\n\n%s gecesi %s." % [Years.date_of(int(plan.chapter) + 1), "açıldı" if before <= int(plan.chapter) else "seni bekliyor"]) if victory else ""]
	_end_root.visible = true
	if is_instance_valid(_restart_button):
		_restart_button.text = "TEKRAR OYNA" if victory else "TEKRAR DENE"
		_next_button.visible = victory and not NetworkManager.in_match
		_next_button.text = "SIRADAKİ YIL   •   %s" % Years.date_of(int(plan.chapter) + 1)
		if NetworkManager.in_match:
			_restart_button.text = "EKİP LOBİSİNE DÖN"
		call_deferred("_focus_end")
	var saver:= get_node_or_null("/root/SaveManager")
	if is_instance_valid(saver):
		saver.set("_busy", true)
		saver.set("_dirty", false)
	if not _team_round and FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	get_tree().paused = true

## Üçüncü yıldız: gecenin düşmanlarının onda dokuzu.
func _star_kills() -> int:
	var total := 0
	for n in plan.waves + plan.rush:
		total += int(n)
	return roundi((total + int(plan.bosses)) * 0.9)

func _save_record(final_score: int, victory: bool, stars := 0) -> int:
	var config:= ConfigFile.new()
	config.load(RECORD_PATH)
	var chapter := int(plan.chapter)
	var record_key := Years.score_key(chapter)
	var best:= int(config.get_value("records", record_key, 0))
	if final_score > best:
		best = final_score
		config.set_value("records", record_key, best)
	if victory:
		config.set_value("records", "chapter%d_done" % chapter, true)
		config.set_value("records", "chapter%d_stars" % chapter, maxi(stars, int(config.get_value("records", "chapter%d_stars" % chapter, 0))))
	config.save(RECORD_PATH)
	return best

func _release_save_lock() -> void:
	var saver:= get_node_or_null("/root/SaveManager")
	if is_instance_valid(saver):
		saver.set("_busy", false)

func _restart() -> void:
	if _team_round:
		Engine.set_meta("rn_lobby",true)
		_to_menu()
		return
	_release_save_lock()
	get_tree().paused = false
	get_tree().reload_current_scene()

func _next_year() -> void:
	NetworkManager.chapter = int(plan.chapter) + 1
	_restart()

func _to_menu() -> void:
	NetworkManager.close_session(false)
	_release_save_lock()
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)


func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 30
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer)
	var root:= Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(root)


	var edge:= _edge_texture()
	_flash = _edge_rect(root, edge)
	_vignette = _edge_rect(root, edge)
	_add_crosshair(root)
	for top in [true, false]:
		var bar:= ColorRect.new()
		bar.color = Color(0, 0, 0, 1)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_right = 1.0
		bar.anchor_top = 0.0 if top else 1.0
		bar.anchor_bottom = 0.0 if top else 1.0
		bar.offset_top = 0.0 if top else -70.0
		bar.offset_bottom = 70.0 if top else 0.0
		bar.visible = false
		root.add_child(bar)
		_letterbox.append(bar)
	_subtitle = _make_label(root, 18, Color("#f4ead9"))
	_subtitle.anchor_left = 0.2
	_subtitle.anchor_right = 0.72
	_subtitle.anchor_top = 1.0
	_subtitle.anchor_bottom = 1.0
	# Kurma düğmelerinin üstünde kalsın, yazı onların içine girmesin.
	_subtitle.offset_top = -236.0
	_subtitle.offset_bottom = -158.0
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_subtitle.modulate.a = 0.0
	_boss_root = Control.new()
	_boss_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_root.anchor_left = 0.5
	_boss_root.anchor_right = 0.5
	_boss_root.offset_left = -180.0
	_boss_root.offset_right = 180.0
	_boss_root.offset_top = 156.0
	_boss_root.offset_bottom = 196.0
	_boss_root.visible = false
	root.add_child(_boss_root)
	var back:= ColorRect.new()
	back.color = Color(0.05, 0.02, 0.02, 0.85)
	back.position = Vector2(0, 18)
	back.size = Vector2(360, 14)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_root.add_child(back)
	_boss_bar = ColorRect.new()
	_boss_bar.color = Color("#c22a2a")
	_boss_bar.position = Vector2(2, 20)
	_boss_bar.size = Vector2(356, 10)
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_root.add_child(_boss_bar)
	_boss_label = _make_label(_boss_root, 14, Color("#ffb0a0"))
	_boss_label.size = Vector2(360, 18)
	_boss_label.text = "KASAP"
	_build_hold_bar(root)


	_timer_label = _make_label(root, 30, Color("#f5c04a"))
	FONTS.make_title(_timer_label, 30)
	_timer_label.add_theme_color_override("font_color", Color("#f5c04a"))
	_timer_label.anchor_left = 0.5
	_timer_label.anchor_right = 0.5
	_timer_label.offset_left = -170.0
	_timer_label.offset_right = 170.0
	_timer_label.offset_top = 8.0
	_timer_label.offset_bottom = 48.0
	_timer_label.text = "GECE  20:00"

	_stats_label = _make_label(root, 15, Color(0.95, 0.93, 0.9, 0.95))
	_stats_label.anchor_left = 0.5
	_stats_label.anchor_right = 0.5
	_stats_label.offset_left = -170.0
	_stats_label.offset_right = 170.0
	_stats_label.offset_top = 46.0
	_stats_label.offset_bottom = 66.0


	_objective_title = _make_label(root, 19, Color("#f5c04a"))
	_objective_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_objective_title.offset_left = 26.0
	_objective_title.offset_right = 480.0
	_objective_title.offset_top = 14.0
	_objective_title.offset_bottom = 38.0
	var rule:= ColorRect.new()
	rule.color = Color(0.96, 0.75, 0.29, 0.85)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.position = Vector2(26, 40)
	rule.size = Vector2(44, 2)
	root.add_child(rule)
	_objective_label = _make_label(root, 18, Color("#f2ece2"))
	_objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_objective_label.offset_left = 26.0
	_objective_label.offset_right = 520.0
	_objective_label.offset_top = 44.0
	_objective_label.offset_bottom = 68.0
	_hud_items = [_timer_label, _stats_label, _objective_title, rule, _objective_label]
	_phase_label = _make_label(root, 40, Color("#ff4a42"))
	FONTS.make_title(_phase_label, 40)
	_phase_label.anchor_left = 0.0
	_phase_label.anchor_right = 1.0
	_phase_label.anchor_top = 0.28
	_phase_label.anchor_bottom = 0.28
	_phase_label.offset_top = 0.0
	_phase_label.offset_bottom = 60.0
	_phase_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_phase_label.modulate.a = 0.0


	_build_broadcast(root)
	_build_end_screen(root)

func _edge_texture() -> GradientTexture2D:
	var gradient:= Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	gradient.colors = PackedColorArray([Color(0.45, 0.0, 0.02, 0.0), Color(0.45, 0.0, 0.02, 0.08), Color(0.42, 0.0, 0.02, 0.88)])
	var texture:= GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.08, 0.5)
	texture.width = 128
	texture.height = 128
	return texture

func _edge_rect(root: Control, texture: Texture2D) -> TextureRect:
	var rect:= TextureRect.new()
	rect.texture = texture
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.modulate.a = 0.0
	root.add_child(rect)
	return rect

class ThreatArc extends Control:
	var bearing:= Vector3.ZERO
	var remaining:= 0.0

	func point_to(offset: Vector3) -> void:
		offset.y = 0.0
		if offset.is_zero_approx():
			return
		bearing = offset.normalized()
		remaining = 1.2
		show()
		set_process(true)
		_process(0.0)

	func _process(delta: float) -> void:
		remaining -= delta
		if remaining <= 0.0:
			hide()
			set_process(false)
			return
		var camera:= get_viewport().get_camera_3d()
		if camera != null:
			var right:= camera.global_basis.x
			right.y = 0.0
			right = right.normalized()
			rotation = atan2(bearing.dot(right), bearing.dot(Vector3.UP.cross(right)))
		modulate.a = smoothstep(0.0, 0.8, remaining)

	func _draw() -> void:
		var ink:= Color(0.1, 0.01, 0.01, 0.85)
		var red:= Color(1.0, 0.18, 0.08)
		for width in [9.0, 5.0]:
			draw_arc(Vector2.ZERO, 83, - PI / 2 - 0.42, - PI / 2 + 0.42, 24, ink if width > 5 else red, width, true)
		draw_colored_polygon(PackedVector2Array([Vector2(-9, -89), Vector2(0, -99), Vector2(9, -89)]), Color(1, 0.8, 0.55))

var _threat: ThreatArc

func show_attack_direction(offset: Vector3) -> void:
	if is_instance_valid(_threat):
		_threat.point_to(offset)

func _add_crosshair(root: Control) -> void:
	_threat = ThreatArc.new()
	_threat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_threat)
	_threat.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_threat.hide()
	_threat.set_process(false)
	_battle = preload("res://scripts/savas_hud.gd").new()
	root.add_child(_battle)

func _build_broadcast(root: Control) -> void:
	_broadcast_root = Control.new()
	_broadcast_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_broadcast_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_broadcast_root.visible = false
	root.add_child(_broadcast_root)
	var back:= ColorRect.new()
	back.color = Color(0.0, 0.0, 0.0, 1.0)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_broadcast_root.add_child(back)

	var header:= _make_label(_broadcast_root, 48, Color("#ff3b30"))
	FONTS.make_title(header, 48)
	header.add_theme_constant_override("outline_size", 0)
	header.anchor_right = 1.0
	header.anchor_top = 0.12
	header.anchor_bottom = 0.12
	header.offset_bottom = 66.0
	header.text = "ACİL DURUM YAYINI"
	var rule:= ColorRect.new()
	rule.color = Color(0.85, 0.1, 0.1, 0.9)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.anchor_left = 0.36
	rule.anchor_right = 0.64
	rule.anchor_top = 0.12
	rule.anchor_bottom = 0.12
	rule.offset_top = 72.0
	rule.offset_bottom = 74.0
	_broadcast_root.add_child(rule)
	_broadcast_live = _make_label(_broadcast_root, 17, Color("#ff6b5e"))
	_broadcast_live.anchor_right = 1.0
	_broadcast_live.anchor_top = 0.12
	_broadcast_live.anchor_bottom = 0.12
	_broadcast_live.offset_top = 80.0
	_broadcast_live.offset_bottom = 102.0
	_broadcast_live.text = "ULUSAL YAYIN  •  CANLI  •  %s  20.00" % plan.date
	_broadcast_body = _make_label(_broadcast_root, 24, Color("#e9eef6"))
	_broadcast_body.add_theme_constant_override("outline_size", 0)
	_broadcast_body.add_theme_constant_override("line_spacing", 4)
	_broadcast_body.anchor_left = 0.14
	_broadcast_body.anchor_right = 0.86
	_broadcast_body.anchor_top = 0.33
	_broadcast_body.anchor_bottom = 0.74
	_broadcast_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_broadcast_body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_broadcast_body.text = BROADCAST_TEXT
	_broadcast_body.visible_ratio = 0.0
	_broadcast_count = _make_label(_broadcast_root, 44, Color("#ff3b30"))
	FONTS.make_title(_broadcast_count, 44)
	_broadcast_count.anchor_right = 1.0
	_broadcast_count.anchor_top = 0.78
	_broadcast_count.anchor_bottom = 0.78
	_broadcast_count.offset_bottom = 60.0

func _build_hold_bar(root: Control) -> void:

	_hold_root = Control.new()
	_hold_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hold_root.anchor_left = 0.5
	_hold_root.anchor_right = 0.5
	_hold_root.offset_left = -200.0
	_hold_root.offset_right = 200.0
	_hold_root.offset_top = 74.0
	_hold_root.offset_bottom = 116.0
	_hold_root.visible = false
	root.add_child(_hold_root)
	var back:= ColorRect.new()
	back.color = Color(0.02, 0.04, 0.03, 0.8)
	back.position = Vector2(0, 22)
	back.size = Vector2(400, 14)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hold_root.add_child(back)
	_hold_bar = ColorRect.new()
	_hold_bar.color = Color(0.4, 1.0, 0.55)
	_hold_bar.position = Vector2(2, 24)
	_hold_bar.size = Vector2(0, 10)
	_hold_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hold_root.add_child(_hold_bar)
	_hold_label = _make_label(_hold_root, 15, Color("#bfffd0"))
	_hold_label.size = Vector2(400, 20)

func _update_hold_bar(inside: bool) -> void:
	if not is_instance_valid(_hold_root):
		return
	_hold_root.visible = stage == Stage.EXTRACT and not finished
	if not _hold_root.visible:
		return
	var progress:= clampf(1.0 - hold_left / float(plan.hold), 0.0, 1.0)
	_hold_bar.size.x = 396.0 * progress
	var pulse:= 0.75 + 0.25 * sin(elapsed * 8.0)
	if harbor:
		_hold_bar.color = Color("#ffad62") if not inside or _contested else Color("#68ece3")
		_hold_label.text = "%s    %d%%" % [("İSKELEYE DÖN" if not inside else ("İSKELEDE DÜŞMAN VAR" if _contested else "FERİBOT KALKIYOR")), int(progress * 100)]
		_hold_label.add_theme_color_override("font_color",_hold_bar.color)
		return
	if not inside:
		_hold_bar.color = Color(0.95, 0.7, 0.2, pulse)
		_hold_label.text = "BÖLGE BOŞ — KOMUTA NOKTASINA DÖN  %d%%" % int(progress * 100.0)
		_hold_label.add_theme_color_override("font_color", Color("#ffd27a"))
	elif _contested:
		_hold_bar.color = Color(1.0, 0.3, 0.25, pulse)
		_hold_label.text = "ÇEKİŞMELİ — DÜŞMAN BÖLGEDE  %d%%" % int(progress * 100.0)
		_hold_label.add_theme_color_override("font_color", Color("#ff9a8a"))
	else:
		_hold_bar.color = Color(0.4, 1.0, 0.55)
		_hold_label.text = ("KOMUTA NOKTASI TUTULUYOR  %d%%" if _defense() else "KOMUTA NOKTASI ELE GEÇİRİLİYOR  %d%%") % int(progress * 100.0)
		_hold_label.add_theme_color_override("font_color", Color("#bfffd0"))

func _enemy_in_zone() -> bool:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var body:= enemy as Node3D
		if body == null or not is_instance_valid(body) or bool(body.get("dead")):
			continue
		var flat:= body.global_position - extract_pos
		flat.y = 0.0
		if flat.length() <= EXTRACT_RADIUS + 1.0:
			return true
	return false

func _make_label(parent: Control, font_size: int, color: Color) -> Label:
	var label:= Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	label.add_theme_constant_override("outline_size", 5)
	parent.add_child(label)
	return label

func _build_end_screen(root: Control) -> void:
	_end_root = Control.new()
	_end_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_end_root.visible = false
	root.add_child(_end_root)
	var dim:= ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.0, 0.0, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_end_root.add_child(dim)
	var center:= CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_root.add_child(center)
	var panel:= PanelContainer.new()
	panel.custom_minimum_size = Vector2(440, 0)
	var panel_style:= StyleBoxFlat.new()
	panel_style.bg_color = Color("#0b0d11")
	panel_style.border_color = Color("#8b2028")
	panel_style.set_border_width_all(3)
	panel_style.set_corner_radius_all(8)
	panel_style.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)
	var column:= VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)
	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	FONTS.make_title(_end_title, 40)
	column.add_child(_end_title)
	_end_text = Label.new()
	_end_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_text.add_theme_font_size_override("font_size", 19)
	_end_text.add_theme_color_override("font_color", Color("#e8dccf"))
	column.add_child(_end_text)
	_next_button = _make_button("SIRADAKİ YIL", _next_year)
	_next_button.visible = false
	column.add_child(_next_button)
	_restart_button = _make_button("TEKRAR DENE", _restart)
	column.add_child(_restart_button)
	column.add_child(_make_button("ANA MENÜ", _to_menu))

func _make_button(caption: String, action: Callable) -> Button:
	var button:= Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0, 62)
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_color_override("font_color", Color.WHITE)
	for state in ["normal", "hover", "pressed", "focus"]:
		var style:= StyleBoxFlat.new()
		style.bg_color = Color("#3a1216") if state != "pressed" else Color("#6b1a20")
		style.border_color = Color("#8b2028")
		style.set_border_width_all(2)
		style.set_corner_radius_all(6)
		button.add_theme_stylebox_override(state, style)
	button.pressed.connect(action)
	return button

# Savaşın ortasında yalnızca hayatta kalan ve henüz doğmamış botları geri getir.
func checkpoint() -> Dictionary:
	var spawner := get_tree().current_scene.get_node("EnemySpawner")
	var pending: Array = spawner._queue.duplicate(true)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not enemy.dead:
			pending.append([enemy.kind,enemy.hunting,0])
	var builder := get_node_or_null("BuildSystem")
	return {
		"stage":stage,"wave":wave,"active":wave_active,"break":wave_break,
		"elapsed":elapsed,"score":score,"kills":kills,"credits":kill_credits,
		"boss":boss_down,"rush":rush_sent,"rushes":rushes,"tasks":task_mask,"hold":hold_left,"charge":relay_charge,
		"pending":pending,"build":builder.checkpoint() if builder else {}
	}

func restore_checkpoint(data: Dictionary) -> void:
	stage = clampi(int(data.get("stage",0)),0,2) as Stage
	wave = clampi(int(data.get("wave",0)),0,plan.waves.size())
	wave_active = bool(data.get("active",false))
	_fed = wave - int(wave_active)
	wave_break = maxf(0.0,float(data.get("break",0)))
	elapsed = maxf(0.0,float(data.get("elapsed",0)))
	score = maxi(0,int(data.get("score",0)))
	kills = maxi(0,int(data.get("kills",0)))
	kill_credits = maxi(0,int(data.get("credits",0)))
	boss_down = bool(data.get("boss",false))
	rush_sent = bool(data.get("rush",false))
	rushes = clampi(int(data.get("rushes",1 if rush_sent else 0)),0,plan.rush.size())
	task_mask = maxi(0,int(data.get("tasks",0)))
	hold_left = clampf(float(data.get("hold",plan.hold)),0.1,float(plan.hold))
	relay_charge = clampf(float(data.get("charge",0)),0,Harbor.RELAY_SECONDS)
	var spawner := get_tree().current_scene.get_node("EnemySpawner")
	for entry in data.get("pending",[]):
		if entry is Array and entry.size() >= 2 and entry[0] in ENEMY_SCRIPT.KIND_STATS:
			spawner._queue.append([entry[0],bool(entry[1]),0])
	var builder := get_node_or_null("BuildSystem")
	if builder:
		builder.restore(data.get("build",{}), wave if not wave_active else wave-1)
	if stage == Stage.EXTRACT:
		_show_extract_beacon()
	_update_objective()
	_caches_announced = caches_found
