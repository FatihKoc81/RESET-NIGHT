extends Node3D
## Gece ilerledikçe artan düşman akışı. Dalga zamanlarını game_director.gd tetikler.

const ENEMY_SCENE := preload("res://scenes/enemies/Enemy.tscn")
const MAP_LIMIT := 31.0
@export var base_interval := 3.6
@export var base_max := 4
var timer := 2.0
var player: Node3D
var _spawn_rng := RandomNumberGenerator.new()

func _ready() -> void:
    player = get_tree().get_first_node_in_group("player")
    _spawn_rng.randomize()

## Dalga düşmanları sıraya girer ve karede bir tane doğar: 10 düşmanı aynı karede
## kurmak telefonda gözle görülür bir donma yapıyordu.
var _queue: Array = []

func pending() -> int:
    return _queue.size()

func _process(delta: float) -> void:
    if not _queue.is_empty():
        # Sahnede aynı anda en fazla bu kadar kişi: kalabalık gecelerde telefon rahat kalır.
        if get_tree().get_nodes_in_group("enemies").size() >= _alive_limit():
            return
        var entry: Array = _queue.pop_front()
        var queued := spawn_one(str(entry[0]))
        if queued != null:
            queued.hunting = bool(entry[1])
        elif int(entry[2]) < 30:
            # Uygun yer bulunamadıysa bir sonraki karede yeniden dene.
            _queue.push_back([entry[0], entry[1], int(entry[2]) + 1])
        return
    var intensity := 0.0
    var director := get_tree().get_first_node_in_group("director")
    if is_instance_valid(director):
        if bool(director.finished):
            return
        if director.has_method("allows_trickle") and not director.allows_trickle():
            return
        intensity = float(director.get_intensity())
    timer -= delta
    if timer > 0.0:
        return
    timer = lerpf(float(director.plan.trickle) if is_instance_valid(director) else base_interval, 0.9, intensity)
    var max_now := (int(director.plan.trickle_max) if is_instance_valid(director) else base_max) + int(round(intensity * 6.0))
    if get_tree().get_nodes_in_group("enemies").size() >= max_now:
        return
    spawn_one(_pick_kind(intensity))

func _alive_limit() -> int:
    var director := get_tree().get_first_node_in_group("director")
    return int(director.plan.alive) if is_instance_valid(director) else 12

## count toplam kişi sayısıdır; tabancalı, kalkanlı, molotofçu ve nişancı bunun içindedir.
func spawn_wave(count: int, gunners := 0, boss := false, extra := {}) -> void:
    var intensity := 0.0
    var director := get_tree().get_first_node_in_group("director")
    if is_instance_valid(director):
        intensity = float(director.get_intensity())
    var squad: Array[String] = []
    for i in range(gunners):
        squad.append("gunner")
    for kind in ["shield", "thrower", "sniper"]:
        for i in range(int(extra.get(kind, 0))):
            squad.append(kind)
    while squad.size() < count:
        squad.append(_pick_kind(intensity + 0.15))
    # Karışık gelsinler; lider(ler) hep en sonda.
    for i in range(squad.size() - 1, 0, -1):
        var j := _spawn_rng.randi_range(0, i)
        var swap := squad[i]
        squad[i] = squad[j]
        squad[j] = swap
    for kind in squad:
        _queue.append([kind, true, 0])
    if boss:
        for i in range(maxi(1, int(extra.get("bosses", 1)))):
            _queue.append(["boss", true, 0])

func _pick_kind(intensity: float) -> String:
    var director := get_tree().get_first_node_in_group("director")
    if is_instance_valid(director) and _spawn_rng.randf() < float(director.plan.runners):
        return "runner"
    var roll := _spawn_rng.randf()
    if intensity > 0.3 and roll < 0.12:
        return "brute"
    if intensity > 0.2 and roll > 0.86:
        return "gunner"
    if roll < 0.15 + intensity * 0.35:
        return "runner"
    return "walker"

func spawn_one(kind: String) -> Node:
    if not is_instance_valid(player):
        player = get_tree().get_first_node_in_group("player")
        return null
    var session_manager := get_node_or_null("/root/NetworkManager")
    # Oyuncunun karşısına daima diğer insan fraksiyonu çıkar.
    var faction: String = session_manager.get_opposing_side() if is_instance_valid(session_manager) else "attack"
    var spawn_position := _entry_spawn_position(faction)
    if spawn_position == Vector3.INF:
        spawn_position = _find_spawn_position()
    if spawn_position == Vector3.INF:
        return null
    var enemy := ENEMY_SCENE.instantiate()
    enemy.kind = kind
    enemy.faction = faction
    var scene_root := get_tree().current_scene
    if scene_root == null:
        scene_root = get_parent()
    if scene_root == null:
        push_warning("EnemySpawner: düşman için sahne kökü bulunamadı")
        enemy.queue_free()
        return null
    # Konum ağaca girmeden verilir: (0,0,0)'da bir an bile duran gövde oradaki oyuncuyu fırlatıyordu.
    enemy.position = spawn_position
    scene_root.add_child(enemy)
    enemy.global_position = spawn_position
    return enemy

## Karakol haritası: saldıranlar dış giriş noktalarından (kapı önü, yol, gedikler), savunanlar
## avludaki noktalardan doğar; oyuncuya 12-48 m uzaklıktaki ve tercihen görünmeyen nokta seçilir.
func _entry_spawn_position(faction: String) -> Vector3:
    var map := get_tree().get_first_node_in_group("karakol_map")
    if map == null or not map.has_method("entry_points") or not is_instance_valid(player):
        return Vector3.INF
    var points: Array = map.entry_points(faction)
    if points.is_empty():
        return Vector3.INF
    var space := get_world_3d().direct_space_state
    var best := Vector3.INF
    var order := range(points.size())
    order.shuffle()
    for i in order:
        var p: Vector3 = points[i]
        var d := Vector2(p.x - player.global_position.x, p.z - player.global_position.z).length()
        if d < 12.0 or d > 48.0:
            continue
        var candidate := p + Vector3(_spawn_rng.randf_range(-1.5, 1.5), 0.06, _spawn_rng.randf_range(-1.5, 1.5))
        var sight := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * 1.2, candidate + Vector3.UP * 1.0)
        sight.exclude = [player.get_rid()]
        if not space.intersect_ray(sight).is_empty():
            return candidate
        if best == Vector3.INF:
            best = candidate
    return best

func _find_spawn_position() -> Vector3:
    if not is_instance_valid(player):
        return Vector3.INF
    var space := get_world_3d().direct_space_state
    var fallback := Vector3.INF
    for attempt in range(14):
        var angle := _spawn_rng.randf_range(0.0, TAU)
        var distance := _spawn_rng.randf_range(15.0, 24.0)
        var candidate := player.global_position + Vector3(cos(angle) * distance, 0.0, sin(angle) * distance)
        if absf(candidate.x) > MAP_LIMIT or absf(candidate.z) > MAP_LIMIT:
            continue
        var floor_query := PhysicsRayQueryParameters3D.create(candidate + Vector3.UP * 40.0, candidate + Vector3.DOWN * 12.0)
        floor_query.exclude = [player.get_rid()]
        var floor_hit := space.intersect_ray(floor_query)
        if floor_hit.is_empty():
            continue
        if floor_hit.normal.dot(Vector3.UP) < 0.72:
            continue
        # Bina çatısı/araç üstü değil, sokak seviyesi.
        if floor_hit.position.y > 0.6:
            continue
        var grounded_position: Vector3 = floor_hit.position + Vector3.UP * 0.06
        var sight_query := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * 1.2, grounded_position + Vector3.UP * 1.0)
        sight_query.exclude = [player.get_rid()]
        var sight_hit := space.intersect_ray(sight_query)
        if not sight_hit.is_empty():
            return grounded_position
        if fallback == Vector3.INF:
            fallback = grounded_position
    return fallback
