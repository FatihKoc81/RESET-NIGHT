extends SceneTree

const SCENES := [
    "res://scenes/ui/OpeningCinematic.tscn",
    "res://scenes/ui/MainMenu3D.tscn",
    "res://scenes/maps/Map3D.tscn",
    "res://scenes/player/Player3D.tscn",
    "res://scenes/ui/MobileControls.tscn",
    "res://scenes/enemies/HumanRaider.tscn",
    "res://scenes/enemies/Enemy.tscn"
]
const PLAYABLE_SCENE := "res://scenes/Main3D.tscn"

func _initialize() -> void:
    call_deferred("_validate")

func _validate() -> void:
    var failures: Array[String] = []
    await _validate_menu_gamepad(failures)
    for path in SCENES:
        var packed := ResourceLoader.load(path) as PackedScene
        if packed == null:
            failures.append("%s: PackedScene yüklenemedi" % path)
            continue
        var instance := packed.instantiate()
        if instance == null:
            failures.append("%s: instantiate başarısız" % path)
            continue
        root.add_child(instance)
        await process_frame
        instance.queue_free()
        await process_frame
        print("SCENE OK: ", path)

    # Boot the complete playable scene and validate its actual runtime wiring.
    var playable := ResourceLoader.load(PLAYABLE_SCENE) as PackedScene
    if playable == null:
        failures.append("%s: oynanabilir ana sahne yüklenemedi" % PLAYABLE_SCENE)
    else:
        var game := playable.instantiate()
        if game == null:
            failures.append("%s: ana sahne instantiate edilemedi" % PLAYABLE_SCENE)
        else:
            root.add_child(game)
            current_scene = game
            await process_frame
            await process_frame
            await process_frame
            var player := get_first_node_in_group("player")
            var director := get_first_node_in_group("director")
            var hud := get_first_node_in_group("hud")
            var camera: Camera3D = null
            if is_instance_valid(player):
                camera = player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
            var spawner := game.get_node_or_null("EnemySpawner")
            var director_node := get_first_node_in_group("director")
            if is_instance_valid(director_node):
                if not bool(director_node.get("intro_active")):
                    failures.append("Main3D: açılış sinematiği başlamadı")
                director_node.skip_intro()
                await process_frame
            var buildings := 0
            for node in game.find_children("Building_*", "MeshInstance3D", true, false):
                var mesh := (node as MeshInstance3D).mesh
                if mesh == null:
                    failures.append("Şehir: bina modeli yüklenemedi (%s)" % node.name)
                    continue
                buildings += 1
                var mat := mesh.surface_get_material(0) as BaseMaterial3D
                if mat != null and mat.vertex_color_use_as_albedo:
                    failures.append("Şehir: bina malzemesinde vertex rengi kapatılmadı")
            if buildings < 6:
                failures.append("Şehir: en az 6 dokulu bina bekleniyordu (%d)" % buildings)
            if game.find_children("Street_4Lane_Tiles", "MultiMeshInstance3D", true, false).is_empty():
                failures.append("Şehir: cadde parçaları yok")
            var pmodel := get_first_node_in_group("player").get_node_or_null("Visual") if get_first_node_in_group("player") != null else null
            if pmodel == null or pmodel.get("anim") == null:
                failures.append("Oyuncu: animasyonlu insan modeli yok")
            if not is_instance_valid(player):
                failures.append("Main3D: oyuncu grubu bulunamadı")
            if not is_instance_valid(director):
                failures.append("Main3D: GameDirector başlatılmadı")
            else:
                if float(director.get("time_left")) <= 0.0:
                    failures.append("Main3D: ilk bölüm gece sayacı başlamadı")
                if not director.has_method("_update_objective"):
                    failures.append("Main3D: ilk bölüm görev sistemi eksik")
                if get_nodes_in_group("loot_containers").size() != 3:
                    failures.append("Main3D: ilk bölümde üç malzeme sandığı bulunamadı")
            if not is_instance_valid(hud):
                failures.append("Main3D: HUD başlatılmadı")
            if not is_instance_valid(camera):
                failures.append("Main3D: oyuncunun üçüncü şahıs kamerası bulunamadı")
            elif get_root().get_camera_3d() != camera:
                camera.make_current()
                await process_frame
                if get_root().get_camera_3d() != camera:
                    failures.append("Main3D: üçüncü şahıs kamerası viewport tarafından etkinleştirilemedi")
            if not is_instance_valid(spawner):
                failures.append("Main3D: EnemySpawner eksik")
            elif is_instance_valid(player):
                var faction_manager := root.get_node_or_null("NetworkManager")
                if not is_instance_valid(faction_manager):
                    failures.append("Main3D: fraksiyon yöneticisi bulunamadı")
                else:
                    # Fraksiyon yöneticisi iki geçerli tarafı ve geçersiz girdiyi korumalı.
                    if not faction_manager.set_player_side("attack") or faction_manager.get_opposing_side() != "defense":
                        failures.append("Fraksiyon: TAARRUZ seçimi SAVUNMA karşı tarafına çevrilmedi")
                    if faction_manager.set_player_side("zombie") or faction_manager.get_player_side() != "attack":
                        failures.append("Fraksiyon: geçersiz taraf mevcut seçimi bozdu")
                    # SAVUNMA oyuncusuna SALDIRI tarafında insan düşman üretilmeli.
                    faction_manager.set_player_side("defense")
                    spawner.spawn_one("walker")
                    await physics_frame
                    var spawned := get_nodes_in_group("enemies")
                    if spawned.is_empty():
                        failures.append("Main3D: SAVUNMA akışında insan düşman üretilemedi")
                    else:
                        var first_enemy: Node = spawned[0]
                        if str(first_enemy.get("faction")) != "attack":
                            failures.append("Main3D: SAVUNMA oyuncusunun karşısında SALDIRI fraksiyonu üretilmedi")
                        if not first_enemy.is_in_group("human_raiders"):
                            failures.append("Main3D: üretilen düşman insan NPC grubunda değil")
                        var human_visual := first_enemy.get_node_or_null("Visual")
                        if not is_instance_valid(human_visual):
                            failures.append("Main3D: insan düşmanın 3D görseli eksik")
                        else:
                            var visual_script := human_visual.get_script() as Script
                            if visual_script == null or visual_script.resource_path != "res://scripts/human_model.gd":
                                failures.append("Main3D: düşman görseli doğrulanmış insan karakter betiğini kullanmıyor")
                            elif human_visual.get("anim") == null or human_visual.get("skeleton") == null:
                                failures.append("Main3D: düşmanın iskelet/animasyonlu gerçek insan modeli yüklenmedi")
                            elif not human_visual.anim.has_animation("Death") or not human_visual.anim.has_animation("Run"):
                                failures.append("Main3D: insan modelinde koşma/ölüm animasyonu yok")
                            elif human_visual.find_child("PurgeMask", true, false) == null:
                                failures.append("Main3D: SALDIRI düşmanında Arınma maskesi yok")
                    for enemy in get_nodes_in_group("enemies"):
                        enemy.queue_free()
                    await physics_frame

                    # SALDIRI oyuncusuna SAVUNMA tarafında insan düşman üretilmeli.
                    faction_manager.set_player_side("attack")
                    spawner.spawn_one("walker")
                    await physics_frame
                    spawned = get_nodes_in_group("enemies")
                    if spawned.is_empty():
                        failures.append("Main3D: SALDIRI akışında insan düşman üretilemedi")
                    else:
                        var second_enemy: Node = spawned[0]
                        if str(second_enemy.get("faction")) != "defense":
                            failures.append("Main3D: SALDIRI oyuncusunun karşısında SAVUNMA fraksiyonu üretilmedi")
                        if not second_enemy.is_in_group("human_raiders"):
                            failures.append("Main3D: SALDIRI akışındaki karşı karakter insan NPC değil")
                    for enemy in get_nodes_in_group("enemies"):
                        enemy.queue_free()
                    await physics_frame

            if is_instance_valid(director) and is_instance_valid(player) and is_instance_valid(spawner):
                await _validate_chapter(failures, director, player)
                await _validate_gamepad_play(failures, player, hud, director)

            if is_instance_valid(hud):
                if not hud.has_method("toggle_pause") or not hud.has_method("toggle_inventory"):
                    failures.append("Main3D: pause/inventory HUD actions eksik")
                else:
                    hud.toggle_inventory()
                    var inventory_panel := hud.get("inventory_panel") as Control
                    if not is_instance_valid(inventory_panel) or not inventory_panel.visible:
                        failures.append("Main3D: envanter paneli açılamadı")
                    hud.toggle_inventory()
                    hud.toggle_pause()
                    await process_frame
                    if not paused:
                        failures.append("Main3D: duraklatma çalışmadı")
                    hud.toggle_pause()
                    await process_frame
                    if paused:
                        failures.append("Main3D: oyuna devam et çalışmıyor")
            if failures.is_empty():
                print("PLAYABLE BOOT OK: player, camera, HUD, director, enemy, inventory, pause/resume")
            current_scene = null
            game.queue_free()
            await process_frame
            await process_frame
            await process_frame

    if not failures.is_empty():
        for failure in failures:
            push_error(failure)
        quit(1)
        return
    print("SCENE VALIDATION PASSED")
    quit(0)


func _pad_button(button: int, pressed: bool) -> void:
    var event := InputEventJoypadButton.new()
    event.device = 3
    event.button_index = button
    event.pressed = pressed
    event.pressure = 1.0 if pressed else 0.0
    Input.parse_input_event(event)

func _pad_axis(axis: int, value: float) -> void:
    var event := InputEventJoypadMotion.new()
    event.device = 3
    event.axis = axis
    event.axis_value = value
    Input.parse_input_event(event)

func _press(button: int) -> void:
    _pad_button(button, true)
    await process_frame
    await physics_frame
    _pad_button(button, false)
    await process_frame
    await physics_frame

func _validate_menu_gamepad(failures: Array[String]) -> void:
    var menu := (ResourceLoader.load("res://scenes/ui/MainMenu3D.tscn") as PackedScene).instantiate()
    root.add_child(menu)
    for i in range(4):
        await process_frame
    var focused := root.gui_get_focus_owner()
    if not (focused is Button) or not str((focused as Button).text).begins_with("OYUNA BAŞLA"):
        failures.append("Menü: kol için ilk düğme odak almadı")
    else:
        # A (ui_accept) görev brifingini açmalı, B (ui_cancel) ana menüye dönmeli.
        await _press(JOY_BUTTON_A)
        for i in range(3):
            await process_frame
        focused = root.gui_get_focus_owner()
        if not (focused is Button) or not str((focused as Button).text).contains("GÖREVE BAŞLA"):
            failures.append("Menü: kol A ile görev brifingi açılmadı")
        await _press(JOY_BUTTON_B)
        for i in range(3):
            await process_frame
        focused = root.gui_get_focus_owner()
        if not (focused is Button) or not str((focused as Button).text).begins_with("OYUNA BAŞLA"):
            failures.append("Menü: kol B ile ana menüye dönülmedi")
    menu.queue_free()
    await process_frame
    print("MENU GAMEPAD OK" if failures.is_empty() else "MENU GAMEPAD FAIL")

func _kill_all() -> void:
    for enemy in get_nodes_in_group("enemies"):
        if is_instance_valid(enemy):
            enemy.take_damage(99999.0)

func _validate_chapter(failures: Array[String], director: Node, player: Node3D) -> void:
    var before := failures.size()
    var manager := root.get_node_or_null("NetworkManager")
    if is_instance_valid(manager):
        manager.set_player_side("defense")
    _kill_all()
    await physics_frame
    if int(director.stage) != 0:
        failures.append("Bölüm 1: sandık aşamasıyla başlamadı")
    if director.get_objective_position() == Vector3.INF:
        failures.append("Bölüm 1: sandık hedefi gösterilmiyor")
    # Gerçek arama: oyuncu sandığa gider ve etkileşir.
    for container in get_nodes_in_group("loot_containers"):
        player.global_position = container.global_position + Vector3(0.0, 0.4, 0.0)
        player.interact()
        if not bool(container.searching):
            failures.append("Bölüm 1: sandık araması başlamadı (%s, ölü %s, mesafe %.2f)" % [container.container_label, str(player.dead), player.global_position.distance_to(container.global_position)])
        container.search_progress = container.search_time
        await process_frame
        await process_frame
    director.tick(0.3)
    if int(director.stage) != 1:
        failures.append("Bölüm 1: üç sandıktan sonra dalga aşamasına geçilmedi (%d sandık)" % int(director.caches_found))
    player.global_position = Vector3(0, 0.3, 0)
    await physics_frame
    for w in range(3):
        # SAVUNMA'da dalga arası kurma için 15 sn.
        for i in range(24):
            director.tick(1.0)
            if bool(director.wave_active):
                break
        await physics_frame
        await _spawn_queue_empty()
        if not bool(director.wave_active) or int(director.wave) != w + 1:
            failures.append("Bölüm 1: dalga %d başlamadı" % (w + 1))
            break
        var hunters := 0
        for enemy in get_nodes_in_group("enemies"):
            if bool(enemy.hunting):
                hunters += 1
                if str(enemy.faction) != "attack" or not enemy.is_in_group("human_raiders"):
                    failures.append("Bölüm 1: dalga düşmanı insan SALDIRI fraksiyonu değil")
                    break
        if hunters < 3:
            failures.append("Bölüm 1: dalga %d çok az düşman üretti (%d)" % [w + 1, hunters])
        var kinds := {}
        for enemy in get_nodes_in_group("enemies"):
            kinds[str(enemy.kind)] = true
        if w == 1 and not kinds.has("gunner"):
            failures.append("Bölüm 1: dalga 2'de tabancalı düşman yok")
        if w == 2:
            if not kinds.has("boss") or get_nodes_in_group("bosses").is_empty():
                failures.append("Bölüm 1: dalga 3'te KASAP (boss) yok")
        director.tick(0.5)
        if not bool(director.wave_active):
            failures.append("Bölüm 1: dalga düşmanlar ölmeden bitti")
        _kill_all()
        await physics_frame
        director.tick(0.3)
    if int(director.stage) != 2:
        failures.append("Bölüm 1: dalgalardan sonra tahliye aşamasına geçilmedi")
    else:
        director.tick(5.0)
        if float(director.hold_left) < float(director.EXTRACT_HOLD):
            failures.append("Bölüm 1: oyuncu noktada değilken sayaç ilerledi")
        player.global_position = director.EXTRACT_POS + Vector3(0, 0.4, 0)
        await physics_frame
        await physics_frame
        for i in range(30):
            director.tick(1.0)
            if bool(director.finished):
                break
        if not bool(director.boss_down):
            failures.append("Bölüm 1: boss ölümü yöneticiye bildirilmedi")
        if not bool(director.finished) or not bool(director.won):
            failures.append("Bölüm 1: tahliye noktasında dayanınca bölüm kazanılmadı (oyuncu %s, kalan %.1f, ölü %s)" % [player.global_position, float(director.hold_left), str(player.dead)])
        elif not paused:
            failures.append("Bölüm 1: bitiş ekranı oyunu durdurmadı")
        else:
            await process_frame
            var focused := root.gui_get_focus_owner()
            if not (focused is Button):
                failures.append("Bölüm 1: bitiş ekranında kol odağı yok")
    if failures.size() == before:
        print("CHAPTER 1 OK: sandıklar, 3 dalga, tahliye, zafer ekranı")
    # Sonraki testler için durumu sıfırla.
    paused = false
    director.finished = false
    director.won = false
    director.stage = 0
    director.wave = 0
    director.wave_active = false
    director._end_root.visible = false
    _kill_all()
    await physics_frame
    player.global_position = Vector3(0, 0.3, 0)

## Dalga düşmanları karede bir tane doğar; sayım için sıranın bitmesini bekle.
func _spawn_queue_empty() -> void:
    var scene := current_scene if current_scene != null else root
    var spawner := scene.find_child("EnemySpawner", true, false)
    for i in range(120):
        if spawner == null or int(spawner.pending()) == 0:
            return
        await physics_frame

func _validate_gamepad_play(failures: Array[String], player: Node3D, hud: Node, director: Node) -> void:
    var before := failures.size()
    var mobile := root.get_node_or_null("MobileInputManager")
    var expect := {
        "attack": InputEventJoypadButton, "fire_shotgun": InputEventJoypadMotion,
        "interact": InputEventJoypadButton, "pause_game": InputEventJoypadButton,
        "throw_molotov": InputEventJoypadButton, "use_first_aid": InputEventJoypadButton,
        "sprint": InputEventJoypadButton, "move_forward": InputEventJoypadMotion
    }
    for action in expect:
        var bound := false
        for event in InputMap.action_get_events(action):
            if is_instance_of(event, expect[action]) and event.device == -1:
                bound = true
        if not bound:
            failures.append("Kol: '%s' tüm kollara (device -1) bağlı değil" % action)
    # Sol çubuk ileri: oyuncu yürümeli.
    var start := player.global_position
    _pad_axis(JOY_AXIS_LEFT_Y, -1.0)
    for i in range(30):
        await physics_frame
    _pad_axis(JOY_AXIS_LEFT_Y, 0.0)
    await physics_frame
    if player.global_position.distance_to(start) < 1.0:
        failures.append("Kol: sol çubukla oyuncu yürümedi")
    # RT ateş: mermi azalmalı.
    var ammo := int(player.shotgun_ammo)
    _pad_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
    await physics_frame
    await physics_frame
    _pad_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
    await physics_frame
    if int(player.shotgun_ammo) != ammo - 1:
        failures.append("Kol: RT pompalıyı ateşlemedi")
    # X: sopa.
    player.bat_timer = 0.0
    await _press(JOY_BUTTON_X)
    if float(player.bat_timer) <= 0.0:
        failures.append("Kol: X sopayı sallamadı")
    # START duraklatır, odak DEVAM ET'te, B devam ettirir.
    await _press(JOY_BUTTON_START)
    if not paused:
        failures.append("Kol: START oyunu duraklatmadı")
    else:
        var focused := root.gui_get_focus_owner()
        if not (focused is Button) or (focused as Button).text != "OYUNA DEVAM ET":
            failures.append("Kol: duraklatmada DEVAM ET odak almadı")
        await _press(JOY_BUTTON_B)
        if paused:
            failures.append("Kol: B ile oyuna dönülmedi")
    # Oyun sırasında A, dokunmatik düğmelere basmamalı (odak yok).
    if root.gui_get_focus_owner() != null:
        failures.append("Kol: oyun sırasında bir arayüz düğmesi odakta")
    if failures.size() == before:
        print("GAMEPAD PLAY OK: yürü, ateş, sopa, duraklat/devam")
