extends SceneTree
## Separate host/client engine processes over the real WebSocket relay; verify
## actual in-game scene, human identities, bots and lobby seat reconnect.
var net:Node
var host:=false
var evidence:=""
var count:=2
var slot:=1
func _initialize()->void:
	if OS.get_environment("RN_TEST")!="1":
		quit(2)
		return
	call_deferred("_run")
func wait_until(condition:Callable,seconds:int,label:String)->bool:
	var limit:=Time.get_ticks_msec()+seconds*1000
	while not condition.call():
		if Time.get_ticks_msec()>limit:
			push_error("TIMEOUT "+label+" "+net.status_text)
			quit(1)
			return false
		await process_frame
		await create_timer(.04).timeout
	return true
func _run()->void:
	net=root.get_node("NetworkManager")
	var args:=OS.get_cmdline_user_args()
	host=args[0]=="host"
	evidence=args[1]
	count=int(args[2]) if args.size()>2 else 2
	slot=int(args[3]) if args.size()>3 else 1
	Engine.set_meta("rn_anons_heard",true)
	change_scene_to_file("res://scenes/ui/MainMenu3D.tscn")
	await scene_changed
	await process_frame
	current_scene._show_coop()
	await process_frame
	if host:
		assert(net.host_game()==OK)
		if not await wait_until(func():return net.room_code.length()==10,15,"host private room"):return
		FileAccess.open(evidence+"/room.txt",FileAccess.WRITE).store_string(net.room_code)
		print("ONLINE HOST ROOM READY")
		if not await wait_until(func():return net.connected_peers.size()==count-1 and _all_ready(),60,"actual guest and reconnect"):return
		print("ONLINE HOST REAL GUESTS ",net.connected_peers)
		assert(net.start_match(1,"defense"))
	else:
		if not await wait_until(func():return FileAccess.file_exists(evidence+"/room.txt"),30,"room code"):return
		var code:=FileAccess.get_file_as_string(evidence+"/room.txt")
		assert(net.join_game(code)==OK)
		if not await wait_until(func():return net.room_code==code and net.connected_peers.has(1),20,"joined host"):return
		var peer:=root.multiplayer.multiplayer_peer
		var id:=peer.get_unique_id()
		assert(id!=1)
		print("ONLINE GUEST JOINED ",id)
		peer._wire.close(1001,"qa reconnect")
		if not await wait_until(func():return peer._reconnect_until>0,15,"reconnect started"):return
		if not await wait_until(func():return peer._reconnect_until==0 and peer.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED,27,"reconnect completed"):return
		assert(peer.get_unique_id()==id)
		FileAccess.open(evidence+"/reconnected-%d.txt"%slot,FileAccess.WRITE).store_string("same identity")
		print("ONLINE GUEST RECONNECTED SAME ID")
	if not await wait_until(func():return net.live and is_instance_valid(net.team) and not net.team.warmup,90,"actual match"):return
	var team:Node=net.team
	assert(net.roster.size()==count and team.members.size()==count-1)
	assert(get_nodes_in_group("allies").size()==4-count)
	assert(team.my_id==root.multiplayer.get_unique_id())
	print("ONLINE MATCH PASS ",args[0]," same scene real identities=",net.roster)
	await create_timer(1.0).timeout
	net.close_session(false)
	quit(0)

func _all_ready()->bool:
	for i in range(1,count):
		if not FileAccess.file_exists(evidence+"/reconnected-%d.txt"%i): return false
	return true
