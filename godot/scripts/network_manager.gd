extends Node
## İnternette özel oda koduyla 2–4 kişi. Her haritada tek bir görev yöneticisi ve tek bir bot simülasyonu çalışır.
signal lobby_status_changed(message: String)
signal peer_joined(peer_id: int)
signal peer_left(peer_id: int)

const DEFAULT_PORT := 2456 # Compatibility signature only, no LAN UI or connection.
const OnlinePeer:=preload("res://scripts/online_relay_peer.gd")
const GAME := "res://scenes/Main3D.tscn"
const MENU := "res://scenes/ui/MainMenu3D.tscn"
const VALID_PLAYER_SIDES := ["defense","attack"]
var game_mode := "solo"
var chapter := 1
var player_side := "defense"
var is_host := false
var status_text := "Oda oluştur veya bir arkadaşına katıl."
var connected_peers: Array[int] = []
var roster: Array[int] = []
var in_match := false
var live := false
var team: Node
var _loaded := {}
var _load_time := 0.0
var room_code:=""
var _closing := false

func set_player_side(value: String) -> bool:
	var normalized := value.strip_edges().to_lower()
	if not VALID_PLAYER_SIDES.has(normalized):
		return false
	player_side = normalized
	return true

func get_player_side() -> String:
	return player_side if VALID_PLAYER_SIDES.has(player_side) else "defense"

func get_opposing_side() -> String:
	return "attack" if get_player_side() == "defense" else "defense"

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func _relay_endpoint()->String:
	# No unapproved public endpoint or API keys; deployment sets this project
	# property to the owner's authorized WSS relay. Local QA is explicit only.
	if OS.get_environment("RN_TEST")=="1" and not OS.get_environment("RN_RELAY_URL").is_empty():
		return OS.get_environment("RN_RELAY_URL")
	return str(ProjectSettings.get_setting("network/reset_night/relay_url",""))

func host_game(_port:int=DEFAULT_PORT,_max_clients:int=3)->int:
	return _connect_online(true,"")

func join_game(code:String,_port:int=DEFAULT_PORT)->int:
	code=code.strip_edges().to_upper().replace("-","").replace(" ","")
	if code.length()!=10:
		_set_status("Arkadaşının 10 karakterli özel oda kodunu gir.")
		return ERR_INVALID_PARAMETER
	for ch in code:
		if not "ABCDEFGHJKLMNPQRSTUVWXYZ23456789".contains(ch):
			_set_status("Oda kodundaki karakterleri kontrol et.")
			return ERR_INVALID_PARAMETER
	return _connect_online(false,code)

func _connect_online(host:bool,code:String)->int:
	close_session(false)
	var endpoint:=_relay_endpoint()
	if endpoint.is_empty():
		_set_status("Çevrimiçi sunucu henüz yapılandırılmadı.")
		return ERR_UNCONFIGURED
	var peer:=OnlinePeer.new()
	peer.room_ready.connect(func(value:String)->void:
		room_code=value
		if is_host: _host_status()
		else: _set_status("Bağlandın. Oda sahibinin görevi başlatmasını bekle.")
	)
	peer.room_status.connect(_set_status)
	var result:=peer.open(endpoint,host,code)
	if result!=OK:
		_set_status("İnternet bağlantısı başlatılamadı.")
		return result
	is_host=host
	game_mode="coop"
	multiplayer.multiplayer_peer=peer
	_set_status("İnternet üzerinden özel odaya bağlanılıyor…")
	return OK

func close_session(emit_status: bool = true) -> void:
	_closing = true
	team = null
	in_match = false
	live = false
	_loaded.clear()
	roster.clear()
	if multiplayer.multiplayer_peer != null and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	game_mode = "solo"
	is_host = false
	connected_peers.clear()
	room_code=""
	_closing = false
	if emit_status:
		_set_status("Lobi bağlantısı kapatıldı.")

func _host_status() -> void:
	_set_status("Özel oda kodu   %s     •     %d/4 oyuncu" % [room_code,connected_peers.size()+1])

func _on_peer_connected(id: int) -> void:
	if _closing or game_mode != "coop":
		return
	if not connected_peers.has(id):
		connected_peers.append(id)
	if is_host:
		_host_status()
	peer_joined.emit(id)

func _on_peer_disconnected(id: int) -> void:
	if _closing or game_mode != "coop":
		return
	connected_peers.erase(id)
	roster.erase(id)
	_loaded.erase(id)
	if is_instance_valid(team):
		team.remove_member(id)
	if is_host:
		_host_status()
		_try_start()
	peer_left.emit(id)

func _on_connected_to_server() -> void:
	_set_status("Bağlandın. Oda sahibinin görevi başlatmasını bekle.")

func _on_connection_failed() -> void:
	_disconnect_to_menu.call_deferred("Bağlantı başarısız. İnternet bağlantını ve oda kodunu kontrol et.")

func _on_server_disconnected() -> void:
	if not _closing and game_mode == "coop":
		_disconnect_to_menu.call_deferred("Oda sahibi bağlantıyı kapattı.")

func _disconnect_to_menu(message: String) -> void:
	if game_mode != "coop":
		return
	var leave: bool = in_match and (not is_instance_valid(team) or not team.director.finished)
	close_session(false)
	_set_status(message)
	if leave:
		get_tree().paused = false
		Engine.set_meta("rn_lobby",true)
		get_tree().change_scene_to_file(MENU)

func _set_status(message: String) -> void:
	status_text = message
	lobby_status_changed.emit(message)

func start_match(year: int, side: String) -> bool:
	if not is_host or in_match or connected_peers.is_empty():
		_set_status("Başlamak için en az bir arkadaşının odaya katılması gerekiyor.")
		return false
	var ids := PackedInt32Array([1])
	ids.append_array(PackedInt32Array(connected_peers))
	multiplayer.multiplayer_peer.refuse_new_connections = true
	var years := preload("res://scripts/purge_years.gd")
	_enter_level.rpc(clampi(year, 1, maxi(2, years.open_until())), side, ids)
	return true

@rpc("authority","call_local","reliable")
func _enter_level(year: int, side: String, ids: PackedInt32Array) -> void:
	if game_mode != "coop" or in_match or not ids.has(multiplayer.get_unique_id()):
		return
	roster.assign(Array(ids))
	chapter = year
	set_player_side(side)
	in_match = true
	live = false
	_load_time = 0.0
	_loaded.clear()
	if get_tree().change_scene_to_file(GAME) != OK:
		_disconnect_to_menu.call_deferred("Harita açılamadı.")

func prepare_round(origin: Vector3, facing: float) -> void:
	team = load("res://scripts/coop_round.gd").new()
	team.name = "TeamRound"
	get_tree().current_scene.add_child(team)
	team.setup(origin,facing)
	if is_host:
		_loaded[1] = true
		_try_start()
	else:
		_loaded_level.rpc_id(1)

@rpc("any_peer","call_remote","reliable")
func _loaded_level() -> void:
	var sender := multiplayer.get_remote_sender_id()
	if is_host and in_match and roster.has(sender):
		_loaded[sender] = true
		_try_start()

func _try_start() -> void:
	if not is_host or not in_match or live or _loaded.size() < roster.size() or not is_instance_valid(team):
		return
	_go.rpc()

@rpc("authority","call_local","reliable")
func _go() -> void:
	if in_match and is_instance_valid(team):
		live = true
		team.start.call_deferred()

func _process(delta: float) -> void:
	if in_match and not live:
		_load_time += delta
		if _load_time > 60.0:
			_disconnect_to_menu("Bir oyuncu yüklemeyi tamamlayamadı. Odayı yeniden kur.")

@rpc("any_peer","call_remote","unreliable_ordered",1)
func move_member(pos: Vector3, yaw: float, light: bool) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if live and is_host and roster.has(sender) and is_instance_valid(team):
		team.receive_pose(sender,pos,yaw,light)

@rpc("any_peer","call_remote","reliable")
func action(kind: int, angle: Vector2, weapon: String, focused: bool) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if live and is_host and roster.has(sender) and is_instance_valid(team):
		team.perform(sender,kind,angle,weapon,focused)

@rpc("authority","call_remote","unreliable_ordered",1)
func snapshot(stats: PackedFloat32Array, actors: PackedFloat32Array, bots: PackedFloat32Array, foes: PackedFloat32Array) -> void:
	if live and is_instance_valid(team) and not team.director.finished:
		team.apply_state(stats,actors,bots,foes)

@rpc("authority","call_remote","reliable")
func cue(event: String, number: int, pos: Vector3) -> void:
	if live and is_instance_valid(team) and not team.director.finished:
		team.receive_cue(event,number,pos)

@rpc("authority","call_remote","reliable")
func round_over(won: bool, stats: PackedFloat32Array) -> void:
	if live and is_instance_valid(team) and not team.director.finished:
		team.apply_stats(stats)
		team.director._end(won)
